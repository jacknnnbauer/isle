#include <windows.h>

#include <atomic>
#include <thread>

// The engine sleeps on a thread pool timer until the next frame is due. On some
// machines that timer fires one or two refreshes late and every animation runs
// at 20 frames per second, although a frame takes only a few milliseconds.
// While frames are being requested, a precise timer wakes the engine instead.

namespace {

constexpr ULONGLONG kKeepAwakeMs = 60;

std::atomic<ULONGLONG> g_until{0};
HANDLE g_wake = nullptr;

HWND FindTaskRunnerWindow() {
  HWND window = nullptr;
  while ((window = ::FindWindowExW(HWND_MESSAGE, window,
                                   L"FlutterTaskRunnerWindow", nullptr))) {
    DWORD process = 0;
    ::GetWindowThreadProcessId(window, &process);
    if (process == ::GetCurrentProcessId()) {
      return window;
    }
  }
  return nullptr;
}

void Run() {
  HANDLE timer = ::CreateWaitableTimerExW(
      nullptr, nullptr, CREATE_WAITABLE_TIMER_HIGH_RESOLUTION,
      TIMER_ALL_ACCESS);
  if (!timer) {
    return;  // Before Windows 10 1803: keep the engine's own timing.
  }
  HWND window = nullptr;
  while (::WaitForSingleObject(g_wake, INFINITE) == WAIT_OBJECT_0) {
    while (::GetTickCount64() < g_until.load()) {
      if (!window || !::IsWindow(window)) {
        window = FindTaskRunnerWindow();
      }
      if (window) {
        ::PostMessage(window, WM_NULL, 0, 0);
      }
      LARGE_INTEGER due;
      due.QuadPart = -15000;  // 1.5 ms
      ::SetWaitableTimer(timer, &due, 0, nullptr, nullptr, FALSE);
      ::WaitForSingleObject(timer, INFINITE);
    }
  }
}

}  // namespace

// Called from lib/desktop_binding.dart each time a frame is requested. When the
// app plays in the background nobody watches closely; the engine's own, slower
// timing saves power.
extern "C" __declspec(dllexport) void IsleFrameRequested(bool in_use) {
  if (!in_use) {
    DWORD process = 0;
    ::GetWindowThreadProcessId(::GetForegroundWindow(), &process);
    if (process != ::GetCurrentProcessId()) {
      return;
    }
  }
  static const bool started = [] {
    g_wake = ::CreateEventW(nullptr, FALSE, FALSE, nullptr);
    std::thread(Run).detach();
    return true;
  }();
  (void)started;
  g_until = ::GetTickCount64() + kKeepAwakeMs;
  ::SetEvent(g_wake);
}
