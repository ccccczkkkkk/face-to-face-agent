#include "windows_ocr_plugin.h"

#include <commdlg.h>
#include <flutter/standard_method_codec.h>

#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.Streams.h>
#include <winrt/Windows.Storage.h>

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

namespace {

constexpr UINT kRunTaskMessage = WM_APP + 141;
constexpr wchar_t kWindowClassName[] = L"FaceAgentWindowsOcrWindow";

std::string WideToUtf8(const std::wstring& value) {
  if (value.empty()) return {};
  const int size = WideCharToMultiByte(CP_UTF8, 0, value.data(),
                                       static_cast<int>(value.size()), nullptr,
                                       0, nullptr, nullptr);
  if (size <= 0) return {};
  std::string out(size, '\0');
  WideCharToMultiByte(CP_UTF8, 0, value.data(), static_cast<int>(value.size()),
                      out.data(), size, nullptr, nullptr);
  return out;
}

std::wstring Utf8ToWide(const std::string& value) {
  if (value.empty()) return {};
  const int size = MultiByteToWideChar(CP_UTF8, 0, value.data(),
                                       static_cast<int>(value.size()), nullptr,
                                       0);
  if (size <= 0) return {};
  std::wstring out(size, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, value.data(), static_cast<int>(value.size()),
                      out.data(), size);
  return out;
}

std::wstring LanguageTagFor(const std::string& code) {
  if (code == "ja") return L"ja";
  if (code == "zh-Hant") return L"zh-Hant-TW";
  if (code == "zh" || code == "zh-Hans") return L"zh-Hans-CN";
  return L"en-US";
}

bool PickImageFilePath(HWND owner, std::string* out_path) {
  wchar_t file_buffer[MAX_PATH * 4] = {};
  OPENFILENAMEW ofn = {};
  ofn.lStructSize = sizeof(ofn);
  ofn.hwndOwner = owner;
  ofn.lpstrFilter =
      L"Images\0*.png;*.jpg;*.jpeg;*.webp;*.bmp\0All Files\0*.*\0";
  ofn.lpstrFile = file_buffer;
  ofn.nMaxFile = static_cast<DWORD>(std::size(file_buffer));
  ofn.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;
  if (!GetOpenFileNameW(&ofn)) {
    return false;
  }
  *out_path = WideToUtf8(file_buffer);
  return true;
}

bool ReadClipboardImageBytes(HWND owner,
                             std::vector<uint8_t>* out_bytes,
                             std::string* out_ext) {
  if (!OpenClipboard(owner)) return false;

  bool ok = false;
  const UINT png_format = RegisterClipboardFormatW(L"PNG");
  if (png_format != 0 && IsClipboardFormatAvailable(png_format)) {
    HANDLE handle = GetClipboardData(png_format);
    if (handle != nullptr) {
      const SIZE_T size = GlobalSize(handle);
      const void* data = GlobalLock(handle);
      if (data != nullptr && size > 0) {
        const auto* bytes = static_cast<const uint8_t*>(data);
        out_bytes->assign(bytes, bytes + size);
        *out_ext = ".png";
        ok = true;
      }
      if (data != nullptr) GlobalUnlock(handle);
    }
  }

  if (!ok) {
    const UINT dib_format =
        IsClipboardFormatAvailable(CF_DIBV5) ? CF_DIBV5 : CF_DIB;
    if (IsClipboardFormatAvailable(dib_format)) {
      HANDLE handle = GetClipboardData(dib_format);
      if (handle != nullptr) {
        const SIZE_T dib_size = GlobalSize(handle);
        const void* data = GlobalLock(handle);
        if (data != nullptr && dib_size >= sizeof(BITMAPINFOHEADER)) {
          const auto* header = static_cast<const BITMAPINFOHEADER*>(data);
          DWORD palette_entries = header->biClrUsed;
          if (palette_entries == 0 && header->biBitCount <= 8) {
            palette_entries = 1u << header->biBitCount;
          }
          DWORD mask_bytes = 0;
          if (header->biSize == sizeof(BITMAPINFOHEADER) &&
              header->biCompression == BI_BITFIELDS) {
            mask_bytes = 3 * sizeof(DWORD);
          }
          const DWORD pixel_offset =
              sizeof(BITMAPFILEHEADER) + header->biSize + mask_bytes +
              palette_entries * sizeof(RGBQUAD);
          const DWORD file_size =
              static_cast<DWORD>(sizeof(BITMAPFILEHEADER) + dib_size);
          BITMAPFILEHEADER file_header = {};
          file_header.bfType = 0x4D42;  // 'BM'
          file_header.bfSize = file_size;
          file_header.bfOffBits = pixel_offset;

          out_bytes->resize(sizeof(BITMAPFILEHEADER) + dib_size);
          std::memcpy(out_bytes->data(), &file_header, sizeof(file_header));
          std::memcpy(out_bytes->data() + sizeof(file_header), data, dib_size);
          *out_ext = ".bmp";
          ok = true;
        }
        if (data != nullptr) GlobalUnlock(handle);
      }
    }
  }

  CloseClipboard();
  return ok;
}

flutter::EncodableMap RunWinRtOcr(const std::string& image_path,
                                  const std::string& language_code) {
  using namespace winrt::Windows::Globalization;
  using namespace winrt::Windows::Graphics::Imaging;
  using namespace winrt::Windows::Media::Ocr;
  using namespace winrt::Windows::Storage;

  const auto start = std::chrono::steady_clock::now();

  // WinRT StorageFile expects backslash-separated absolute Windows paths.
  std::wstring win_path = Utf8ToWide(image_path);
  std::replace(win_path.begin(), win_path.end(), L'/', L'\\');

  StorageFile file = StorageFile::GetFileFromPathAsync(win_path).get();
  Streams::IRandomAccessStream stream = file.OpenReadAsync().get();
  BitmapDecoder decoder = BitmapDecoder::CreateAsync(stream).get();
  const uint32_t orig_w = decoder.PixelWidth();
  const uint32_t orig_h = decoder.PixelHeight();

  const uint32_t max_dim = OcrEngine::MaxImageDimension();
  BitmapTransform transform;
  double scale = 1.0;
  const uint32_t longest = std::max(orig_w, orig_h);
  if (longest > max_dim && longest > 0) {
    scale = static_cast<double>(max_dim) / static_cast<double>(longest);
    transform.ScaledWidth(
        std::max<uint32_t>(1, static_cast<uint32_t>(orig_w * scale)));
    transform.ScaledHeight(
        std::max<uint32_t>(1, static_cast<uint32_t>(orig_h * scale)));
    transform.InterpolationMode(BitmapInterpolationMode::Fant);
  }

  SoftwareBitmap bitmap =
      decoder
          .GetSoftwareBitmapAsync(BitmapPixelFormat::Bgra8,
                                  BitmapAlphaMode::Premultiplied, transform,
                                  ExifOrientationMode::RespectExifOrientation,
                                  ColorManagementMode::DoNotColorManage)
          .get();

  const double proc_w = static_cast<double>(std::max<int32_t>(1, bitmap.PixelWidth()));
  const double proc_h = static_cast<double>(std::max<int32_t>(1, bitmap.PixelHeight()));

  OcrEngine engine = nullptr;
  std::string used_language;
  const std::wstring target_tag = LanguageTagFor(language_code);
  try {
    Language lang(target_tag);
    if (OcrEngine::IsLanguageSupported(lang)) {
      engine = OcrEngine::TryCreateFromLanguage(lang);
      used_language = WideToUtf8(std::wstring(lang.LanguageTag().c_str()));
    }
  } catch (...) {
    engine = nullptr;
  }
  if (!engine) {
    engine = OcrEngine::TryCreateFromUserProfileLanguages();
    if (engine) {
      used_language = WideToUtf8(
          std::wstring(engine.RecognizerLanguage().LanguageTag().c_str()));
    }
  }
  if (!engine) {
    throw std::runtime_error(
        "No supported Windows OCR language pack found for " + language_code);
  }

  OcrResult ocr_result = engine.RecognizeAsync(bitmap).get();
  flutter::EncodableList lines_list;
  for (auto const& line : ocr_result.Lines()) {
    const std::string line_text = WideToUtf8(std::wstring(line.Text().c_str()));
    if (line_text.empty()) continue;

    bool has_rect = false;
    double left = 0.0, top = 0.0, right = 0.0, bottom = 0.0;
    for (auto const& word : line.Words()) {
      const auto rect = word.BoundingRect();
      const double wl = rect.X;
      const double wt = rect.Y;
      const double wr = rect.X + rect.Width;
      const double wb = rect.Y + rect.Height;
      if (!has_rect) {
        left = wl;
        top = wt;
        right = wr;
        bottom = wb;
        has_rect = true;
      } else {
        left = std::min(left, wl);
        top = std::min(top, wt);
        right = std::max(right, wr);
        bottom = std::max(bottom, wb);
      }
    }

    flutter::EncodableMap entry;
    entry[flutter::EncodableValue("text")] = flutter::EncodableValue(line_text);
    entry[flutter::EncodableValue("left")] = flutter::EncodableValue(
        has_rect ? std::clamp(left / proc_w, 0.0, 1.0) : 0.0);
    entry[flutter::EncodableValue("top")] = flutter::EncodableValue(
        has_rect ? std::clamp(top / proc_h, 0.0, 1.0) : 0.0);
    entry[flutter::EncodableValue("right")] = flutter::EncodableValue(
        has_rect ? std::clamp(right / proc_w, 0.0, 1.0) : 1.0);
    entry[flutter::EncodableValue("bottom")] = flutter::EncodableValue(
        has_rect ? std::clamp(bottom / proc_h, 0.0, 1.0) : 1.0);
    lines_list.emplace_back(std::move(entry));
  }

  const auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(
      std::chrono::steady_clock::now() - start);

  flutter::EncodableMap out;
  out[flutter::EncodableValue("width")] =
      flutter::EncodableValue(static_cast<int>(orig_w));
  out[flutter::EncodableValue("height")] =
      flutter::EncodableValue(static_cast<int>(orig_h));
  out[flutter::EncodableValue("language")] =
      flutter::EncodableValue(used_language);
  out[flutter::EncodableValue("elapsedMs")] =
      flutter::EncodableValue(static_cast<int>(elapsed.count()));
  out[flutter::EncodableValue("lines")] = flutter::EncodableValue(lines_list);
  return out;
}

}  // namespace

WindowsOcrPlugin::WindowsOcrPlugin(flutter::FlutterEngine* engine,
                                   HWND parent_hwnd)
    : parent_hwnd_(parent_hwnd), state_(std::make_shared<SharedState>()) {
  CreateMessageWindow();
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      engine->messenger(), "face_agent/windows_ocr",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        HandleMethodCall(call, std::move(result));
      });
}

WindowsOcrPlugin::~WindowsOcrPlugin() {
  {
    std::lock_guard<std::mutex> lock(state_->mutex);
    state_->alive = false;
  }
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
    channel_.reset();
  }
  DestroyMessageWindow();
}

void WindowsOcrPlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto& method = call.method_name();

  if (method == "pickImageFile") {
    std::string path;
    if (!PickImageFilePath(parent_hwnd_, &path)) {
      result->Success(flutter::EncodableValue());
      return;
    }
    result->Success(flutter::EncodableValue(path));
    return;
  }

  if (method == "readClipboardImage") {
    std::vector<uint8_t> bytes;
    std::string ext;
    if (!ReadClipboardImageBytes(parent_hwnd_, &bytes, &ext)) {
      result->Success(flutter::EncodableValue());
      return;
    }
    flutter::EncodableMap map;
    map[flutter::EncodableValue("bytes")] = flutter::EncodableValue(bytes);
    map[flutter::EncodableValue("ext")] = flutter::EncodableValue(ext);
    result->Success(flutter::EncodableValue(map));
    return;
  }

  if (method == "recognizeImage") {
    const auto* args =
        std::get_if<flutter::EncodableMap>(call.arguments());
    if (!args) {
      result->Error("INVALID_ARGS", "Expected map arguments");
      return;
    }
    const auto path_it = args->find(flutter::EncodableValue("imagePath"));
    if (path_it == args->end() ||
        !std::holds_alternative<std::string>(path_it->second)) {
      result->Error("INVALID_ARGS", "imagePath is required");
      return;
    }
    const std::string image_path = std::get<std::string>(path_it->second);
    std::string language = "ja";
    const auto lang_it = args->find(flutter::EncodableValue("language"));
    if (lang_it != args->end() &&
        std::holds_alternative<std::string>(lang_it->second)) {
      language = std::get<std::string>(lang_it->second);
    }

    auto shared_result = std::shared_ptr<
        flutter::MethodResult<flutter::EncodableValue>>(std::move(result));
    auto state = state_;
    std::thread([state, shared_result, image_path, language]() {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      try {
        auto payload = RunWinRtOcr(image_path, language);
        PostToPlatformThread(state, [state, shared_result, payload = std::move(payload)]() {
          if (state->alive) shared_result->Success(flutter::EncodableValue(payload));
        });
      } catch (const winrt::hresult_error& err) {
        const std::string msg =
            WideToUtf8(std::wstring(err.message().c_str()));
        PostToPlatformThread(state, [state, shared_result, msg]() {
          if (state->alive) shared_result->Error("WINRT_OCR_ERROR", msg);
        });
      } catch (const std::exception& err) {
        const std::string msg = err.what();
        PostToPlatformThread(state, [state, shared_result, msg]() {
          if (state->alive) shared_result->Error("WINRT_OCR_ERROR", msg);
        });
      }
      winrt::uninit_apartment();
    }).detach();
    return;
  }

  result->NotImplemented();
}

void WindowsOcrPlugin::PostToPlatformThread(
    const std::shared_ptr<SharedState>& state,
    std::function<void()> task) {
  HWND hwnd = nullptr;
  {
    std::lock_guard<std::mutex> lock(state->mutex);
    if (!state->alive || state->message_window == nullptr) return;
    state->pending_tasks.push(std::move(task));
    hwnd = state->message_window;
  }
  PostMessageW(hwnd, kRunTaskMessage, 0, 0);
}

void WindowsOcrPlugin::DrainPendingTasks() {
  std::queue<std::function<void()>> local;
  {
    std::lock_guard<std::mutex> lock(state_->mutex);
    std::swap(local, state_->pending_tasks);
  }
  while (!local.empty()) {
    auto task = std::move(local.front());
    local.pop();
    if (task) task();
  }
}

bool WindowsOcrPlugin::CreateMessageWindow() {
  HINSTANCE instance = GetModuleHandleW(nullptr);
  WNDCLASSW wc = {};
  wc.lpfnWndProc = WindowsOcrPlugin::MessageWindowProc;
  wc.hInstance = instance;
  wc.lpszClassName = kWindowClassName;
  RegisterClassW(&wc);
  HWND hwnd = CreateWindowExW(0, kWindowClassName, L"", 0, 0, 0, 0, 0,
                              HWND_MESSAGE, nullptr, instance, this);
  std::lock_guard<std::mutex> lock(state_->mutex);
  state_->message_window = hwnd;
  return hwnd != nullptr;
}

void WindowsOcrPlugin::DestroyMessageWindow() {
  HWND hwnd = nullptr;
  {
    std::lock_guard<std::mutex> lock(state_->mutex);
    hwnd = state_->message_window;
    state_->message_window = nullptr;
  }
  if (hwnd != nullptr) {
    DestroyWindow(hwnd);
  }
}

LRESULT CALLBACK WindowsOcrPlugin::MessageWindowProc(HWND hwnd, UINT message,
                                                     WPARAM wparam,
                                                     LPARAM lparam) {
  if (message == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA,
                      reinterpret_cast<LONG_PTR>(cs->lpCreateParams));
    return TRUE;
  }
  auto* self = reinterpret_cast<WindowsOcrPlugin*>(
      GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  if (self != nullptr && message == kRunTaskMessage) {
    self->DrainPendingTasks();
    return 0;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}
