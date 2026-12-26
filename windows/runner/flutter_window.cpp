#include "flutter_window.h"

#include <commctrl.h>
#include <dwmapi.h>
#include <shellapi.h>
#include <windowsx.h>

#include <algorithm>
#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Client size of the mini player, same as MiniPlayer.size in
// lib/widgets/mini_player.dart.
constexpr int kMiniWidth = 400;
constexpr int kMiniHeight = 152;

// Posted to ourselves so the system's move loop starts after the method call
// has returned.
constexpr UINT kStartDrag = WM_APP + 1;

// A window without a title bar that covers the whole screen counts as full
// screen, and an auto-hidden taskbar would never slide in over it.
void LeaveRoomForHiddenTaskbar(HWND window, RECT* client) {
  APPBARDATA bar = {sizeof(bar)};
  if (!(::SHAppBarMessage(ABM_GETSTATE, &bar) & ABS_AUTOHIDE)) {
    return;
  }
  MONITORINFO info = {sizeof(info)};
  ::GetMonitorInfo(::MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                   &info);
  bar.rc = info.rcMonitor;
  for (UINT edge : {ABE_LEFT, ABE_TOP, ABE_RIGHT, ABE_BOTTOM}) {
    bar.uEdge = edge;
    if (!::SHAppBarMessage(ABM_GETAUTOHIDEBAREX, &bar)) {
      continue;
    }
    if (edge == ABE_LEFT) client->left += 2;
    if (edge == ABE_TOP) client->top += 2;
    if (edge == ABE_RIGHT) client->right -= 2;
    if (edge == ABE_BOTTOM) client->bottom -= 2;
  }
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "isle/window",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    HandleWindowCall(call, std::move(result));
  });
  ::SetWindowSubclass(flutter_controller_->view()->GetNativeWindow(), ViewProc,
                      1, reinterpret_cast<DWORD_PTR>(this));
  // Without a frame of its own the window would lose its shadow; one pixel of
  // glass, hidden behind the app, keeps it.
  const MARGINS glass = {1, 1, 1, 1};
  ::DwmExtendFrameIntoClientArea(GetHandle(), &glass);
  // Apply WM_NCCALCSIZE below, which drops the system title bar and border.
  ::SetWindowPos(GetHandle(), nullptr, 0, 0, 0, 0,
                 SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                     SWP_NOACTIVATE);

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    ::RemoveWindowSubclass(flutter_controller_->view()->GetNativeWindow(),
                           ViewProc, 1);
    channel_ = nullptr;
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

int FlutterWindow::GripThickness() {
  return ::MulDiv(5, ::GetDpiForWindow(GetHandle()), 96);
}

LRESULT FlutterWindow::HitTestEdges(POINT screen) {
  if (mini_ || ::IsZoomed(GetHandle())) {
    return HTCLIENT;
  }
  RECT rect;
  ::GetWindowRect(GetHandle(), &rect);
  const int grip = GripThickness();
  const int corner = grip * 3;
  const bool left = screen.x < rect.left + grip;
  const bool right = screen.x >= rect.right - grip;
  const bool top = screen.y < rect.top + grip;
  const bool bottom = screen.y >= rect.bottom - grip;
  if (!left && !right && !top && !bottom) {
    return HTCLIENT;
  }
  const bool near_left = screen.x < rect.left + corner;
  const bool near_right = screen.x >= rect.right - corner;
  const bool near_top = screen.y < rect.top + corner;
  const bool near_bottom = screen.y >= rect.bottom - corner;
  if (near_top && near_left) return HTTOPLEFT;
  if (near_top && near_right) return HTTOPRIGHT;
  if (near_bottom && near_left) return HTBOTTOMLEFT;
  if (near_bottom && near_right) return HTBOTTOMRIGHT;
  if (left) return HTLEFT;
  if (right) return HTRIGHT;
  return top ? HTTOP : HTBOTTOM;
}

LRESULT CALLBACK FlutterWindow::ViewProc(HWND view, UINT message,
                                         WPARAM wparam, LPARAM lparam,
                                         UINT_PTR id, DWORD_PTR self) {
  auto window = reinterpret_cast<FlutterWindow*>(self);
  if (message == WM_NCHITTEST &&
      window->HitTestEdges({GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)}) !=
          HTCLIENT) {
    // The edges belong to the window, so it can be resized there.
    return HTTRANSPARENT;
  }
  return ::DefSubclassProc(view, message, wparam, lparam);
}

void FlutterWindow::HandleWindowCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  HWND window = GetHandle();
  const std::string& method = call.method_name();
  if (method == "drag") {
    ::PostMessage(window, kStartDrag, 0, 0);
  } else if (method == "minimize") {
    ::ShowWindow(window, SW_MINIMIZE);
  } else if (method == "toggleMaximize") {
    ::ShowWindow(window, ::IsZoomed(window) ? SW_RESTORE : SW_MAXIMIZE);
  } else if (method == "close") {
    ::PostMessage(window, WM_CLOSE, 0, 0);
  } else if (method == "setMini") {
    const auto* mini = std::get_if<bool>(call.arguments());
    SetMini(mini && *mini);
  } else if (method == "opacity") {
    const auto* value = std::get_if<double>(call.arguments());
    SetOpacity(value ? *value : 1.0);
  } else {
    result->NotImplemented();
    return;
  }
  result->Success();
}

void FlutterWindow::SetOpacity(double value) {
  HWND window = GetHandle();
  const LONG_PTR style = ::GetWindowLongPtr(window, GWL_EXSTYLE);
  if (value >= 1.0) {
    // Layered windows cost more to draw, so only while fading.
    if (style & WS_EX_LAYERED) {
      ::SetLayeredWindowAttributes(window, 0, 255, LWA_ALPHA);
      ::SetWindowLongPtr(window, GWL_EXSTYLE, style & ~WS_EX_LAYERED);
      ::RedrawWindow(window, nullptr, nullptr,
                     RDW_INVALIDATE | RDW_FRAME | RDW_ALLCHILDREN);
    }
    return;
  }
  if (!(style & WS_EX_LAYERED)) {
    ::SetWindowLongPtr(window, GWL_EXSTYLE, style | WS_EX_LAYERED);
  }
  ::SetLayeredWindowAttributes(
      window, 0, static_cast<BYTE>(std::clamp(value, 0.0, 1.0) * 255),
      LWA_ALPHA);
}

void FlutterWindow::SetMini(bool mini) {
  if (mini == mini_) {
    return;
  }
  HWND window = GetHandle();
  if (!mini) {
    RECT rect;
    ::GetWindowRect(window, &rect);
    mini_origin_ = {rect.left, rect.top};
    has_mini_origin_ = true;
    mini_ = false;
    ::SetWindowPos(window, HWND_NOTOPMOST, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    ::SetWindowPlacement(window, &before_mini_);
    return;
  }

  before_mini_.length = sizeof(before_mini_);
  ::GetWindowPlacement(window, &before_mini_);
  const HMONITOR here = ::MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST);
  mini_ = true;
  if (::IsZoomed(window)) {
    ::ShowWindow(window, SW_RESTORE);
  }
  const double scale = ::GetDpiForWindow(window) / 96.0;
  const int width = static_cast<int>(kMiniWidth * scale);
  const int height = static_cast<int>(kMiniHeight * scale);

  // Where it was last time, otherwise the bottom right corner; always inside
  // the work area of a screen that is still connected.
  MONITORINFO info = {sizeof(info)};
  ::GetMonitorInfo(has_mini_origin_
                       ? ::MonitorFromPoint(mini_origin_,
                                            MONITOR_DEFAULTTONEAREST)
                       : here,
                   &info);
  const RECT& work = info.rcWork;
  const int margin = static_cast<int>(16 * scale);
  int x = work.right - width - margin;
  int y = work.bottom - height - margin;
  if (has_mini_origin_) {
    x = std::clamp<int>(mini_origin_.x, work.left,
                        std::max<int>(work.left, work.right - width));
    y = std::clamp<int>(mini_origin_.y, work.top,
                        std::max<int>(work.top, work.bottom - height));
  }
  ::SetWindowPos(window, HWND_TOPMOST, x, y, width, height, SWP_SHOWWINDOW);
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_NCCALCSIZE:
      if (wparam) {
        // The app covers the whole window: no title bar, and no border line
        // drawn by the system around it.
        if (::IsZoomed(hwnd)) {
          // A maximized window reaches past the screen by the frame.
          RECT& rect = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam)->rgrc[0];
          const LONG top = rect.top;
          const LONG left = rect.left;
          ::DefWindowProc(hwnd, message, wparam, lparam);
          rect.top = top + (rect.left - left);
          LeaveRoomForHiddenTaskbar(hwnd, &rect);
        }
        return 0;
      }
      break;

    case WM_NCHITTEST:
      return HitTestEdges({GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)});

    case WM_GETMINMAXINFO:
      if (mini_) {
        const double scale = ::GetDpiForWindow(hwnd) / 96.0;
        const POINT size = {static_cast<LONG>(kMiniWidth * scale),
                            static_cast<LONG>(kMiniHeight * scale)};
        auto info = reinterpret_cast<MINMAXINFO*>(lparam);
        info->ptMinTrackSize = size;
        info->ptMaxTrackSize = size;
        info->ptMaxSize = size;
        return 0;
      }
      break;

    case WM_SIZE:
      if (channel_ && wparam != SIZE_MINIMIZED &&
          maximized_ != (wparam == SIZE_MAXIMIZED)) {
        maximized_ = wparam == SIZE_MAXIMIZED;
        channel_->InvokeMethod(
            "maximized", std::make_unique<flutter::EncodableValue>(maximized_));
      }
      break;

    case kStartDrag: {
      const int button =
          ::GetSystemMetrics(SM_SWAPBUTTON) ? VK_RBUTTON : VK_LBUTTON;
      if (::GetAsyncKeyState(button) >= 0) {
        return 0;  // Already let go.
      }
      POINT point;
      ::GetCursorPos(&point);
      ::ReleaseCapture();
      // Returns when the drag is over.
      ::SendMessage(hwnd, WM_NCLBUTTONDOWN, HTCAPTION,
                    MAKELPARAM(point.x, point.y));
      // The move loop swallowed the button release; Flutter still needs it.
      if (flutter_controller_) {
        HWND view = flutter_controller_->view()->GetNativeWindow();
        ::GetCursorPos(&point);
        ::ScreenToClient(view, &point);
        ::PostMessage(view, WM_LBUTTONUP, 0, MAKELPARAM(point.x, point.y));
      }
      return 0;
    }

    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
