#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // Requests from the app's own title bar (lib/state/window.dart).
  void HandleWindowCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  // Shrinks to the small always-on-top player, or back to where it was.
  void SetMini(bool mini);

  // 0 is invisible, 1 is solid. Used to fade out while the size changes.
  void SetOpacity(double value);

  // Width of the strip along the window edges that resizes it.
  int GripThickness();

  // HTCLIENT, or the edge or corner under a point on the screen.
  LRESULT HitTestEdges(POINT screen);

  // Lets the edges of the Flutter view fall through to the window behind it.
  static LRESULT CALLBACK ViewProc(HWND view, UINT message, WPARAM wparam,
                                   LPARAM lparam, UINT_PTR id, DWORD_PTR self);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  bool mini_ = false;
  bool maximized_ = false;
  WINDOWPLACEMENT before_mini_ = {};
  // Last place of the mini player in this run.
  bool has_mini_origin_ = false;
  POINT mini_origin_ = {};

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
