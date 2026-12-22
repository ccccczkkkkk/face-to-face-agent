#ifndef RUNNER_WINDOWS_OCR_PLUGIN_H_
#define RUNNER_WINDOWS_OCR_PLUGIN_H_

#include <windows.h>

#include <flutter/encodable_value.h>
#include <flutter/flutter_engine.h>
#include <flutter/method_channel.h>
#include <flutter/method_result.h>

#include <functional>
#include <memory>
#include <mutex>
#include <queue>

class WindowsOcrPlugin {
 public:
  explicit WindowsOcrPlugin(flutter::FlutterEngine* engine, HWND parent_hwnd);
  ~WindowsOcrPlugin();

  WindowsOcrPlugin(const WindowsOcrPlugin&) = delete;
  WindowsOcrPlugin& operator=(const WindowsOcrPlugin&) = delete;

 private:
  struct SharedState {
    std::mutex mutex;
    std::queue<std::function<void()>> pending_tasks;
    HWND message_window = nullptr;
    bool alive = true;
  };

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  static void PostToPlatformThread(const std::shared_ptr<SharedState>& state,
                                   std::function<void()> task);
  void DrainPendingTasks();
  bool CreateMessageWindow();
  void DestroyMessageWindow();
  static LRESULT CALLBACK MessageWindowProc(HWND hwnd, UINT message,
                                            WPARAM wparam, LPARAM lparam);

  HWND parent_hwnd_ = nullptr;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::shared_ptr<SharedState> state_;
};

#endif  // RUNNER_WINDOWS_OCR_PLUGIN_H_
