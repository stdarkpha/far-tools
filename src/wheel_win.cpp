// Explorer integration: a global Alt+` reads the focused Explorer tab (or
// desktop) selection through the Shell COM API. Nothing is loaded into
// explorer.exe.
#include <exdisp.h>
#include <servprov.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <windows.h>
#include <wrl/client.h>

#include <cstdio>
#include <cwchar>
#include <string>
#include <thread>

using Microsoft::WRL::ComPtr;

// Implemented in quick.rs. `data` holds NUL-terminated UTF-8 paths.
extern "C" void wheel_win_event(bool restore, const char *data, size_t len);

namespace {
const wchar_t *CLASS = L"FarToolsHotkey";
constexpr UINT RESTORE = WM_APP;
// Unterminated, so Rust rejects the packet: never act on a partial selection.
const char *INVALID = "?";

bool append(std::string &out, IShellItem *item) {
  PWSTR path = nullptr;
  if (FAILED(item->GetDisplayName(SIGDN_FILESYSPATH, &path)))
    return false;
  const int n = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, path, -1,
                                    nullptr, 0, nullptr, nullptr);
  if (n > 0) {
    const size_t at = out.size();
    out.resize(at + n);
    WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, path, -1, &out[at], n,
                        nullptr, nullptr);
  }
  CoTaskMemFree(path);
  return n > 0;
}

ComPtr<IShellBrowser> browserOf(IDispatch *dispatch) {
  ComPtr<IServiceProvider> provider;
  ComPtr<IShellBrowser> browser;
  if (dispatch && SUCCEEDED(dispatch->QueryInterface(IID_PPV_ARGS(&provider))))
    provider->QueryService(SID_STopLevelBrowser, IID_PPV_ARGS(&browser));
  return browser;
}

ComPtr<IShellBrowser> findBrowser(HWND focus) {
  ComPtr<IShellWindows> windows;
  wchar_t name[32] = {};
  GetClassNameW(focus, name, 32);
  if (FAILED(CoCreateInstance(__uuidof(ShellWindows), nullptr, CLSCTX_ALL,
                              IID_PPV_ARGS(&windows))))
    return nullptr;
  if (!wcscmp(name, L"Progman") || !wcscmp(name, L"WorkerW")) {
    VARIANT location = {}, root = {};
    location.vt = VT_I4;
    location.lVal = CSIDL_DESKTOP;
    long handle = 0;
    ComPtr<IDispatch> desktop;
    windows->FindWindowSW(&location, &root, SWC_DESKTOP, &handle,
                          SWFO_NEEDDISPATCH, &desktop);
    return browserOf(desktop.Get());
  }
  if (wcscmp(name, L"CabinetWClass"))
    return nullptr;
  // Windows 11 tabs share one top-level window; the first tab child is the
  // active one.
  const HWND tab =
      FindWindowExW(focus, nullptr, L"ShellTabWindowClass", nullptr);
  long count = 0;
  windows->get_Count(&count);
  for (long i = 0; i < count; ++i) {
    VARIANT index = {};
    index.vt = VT_I4;
    index.lVal = i;
    ComPtr<IDispatch> dispatch;
    ComPtr<IWebBrowserApp> app;
    SHANDLE_PTR handle = 0;
    if (windows->Item(index, &dispatch) != S_OK || !dispatch ||
        FAILED(dispatch.As(&app)) || FAILED(app->get_HWND(&handle)) ||
        reinterpret_cast<HWND>(handle) != focus)
      continue;
    auto browser = browserOf(dispatch.Get());
    HWND own = nullptr;
    if (browser &&
        (!tab || (SUCCEEDED(browser->GetWindow(&own)) && own == tab)))
      return browser;
  }
  return nullptr;
}

// Selected items, or the current folder when nothing is selected.
std::string selection(HWND focus) {
  std::string out;
  const auto browser = findBrowser(focus);
  ComPtr<IShellView> view;
  ComPtr<IFolderView2> folder;
  if (!browser || FAILED(browser->QueryActiveShellView(&view)) ||
      FAILED(view.As(&folder)))
    return out;
  ComPtr<IShellItemArray> items;
  DWORD count = 0;
  if (folder->GetSelection(FALSE, &items) == S_OK && items)
    items->GetCount(&count);
  if (count > 1024)
    return INVALID;
  for (DWORD i = 0; i < count; ++i) {
    ComPtr<IShellItem> item;
    if (FAILED(items->GetItemAt(i, &item)) || !append(out, item.Get()))
      return INVALID;
  }
  ComPtr<IShellItem> current;
  if (!count && SUCCEEDED(folder->GetFolder(IID_PPV_ARGS(&current))))
    append(out,
           current.Get()); // Virtual folders (This PC) show the empty wheel.
  return out;
}

LRESULT CALLBACK proc(HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
  if (message == WM_HOTKEY) {
    const auto paths = selection(GetForegroundWindow());
    wheel_win_event(false, paths.data(), paths.size());
    return 0;
  }
  if (message == RESTORE) {
    wheel_win_event(true, nullptr, 0);
    return 0;
  }
  return DefWindowProcW(window, message, wparam, lparam);
}
} // namespace

// True when another instance is already running.
// ponytail: two simultaneous cold starts can both win; use a named mutex if
// that matters.
extern "C" bool wheel_win_forward(bool restore) {
  const HWND other = FindWindowExW(HWND_MESSAGE, nullptr, CLASS, nullptr);
  if (!other)
    return false;
  if (restore) {
    DWORD process = 0;
    GetWindowThreadProcessId(other, &process);
    AllowSetForegroundWindow(process);
    PostMessageW(other, RESTORE, 0, 0);
  }
  return true;
}

extern "C" void wheel_win_listen() {
  std::thread([] {
    if (FAILED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED)))
      return;
    WNDCLASSW type = {};
    type.lpfnWndProc = proc;
    type.hInstance = GetModuleHandleW(nullptr);
    type.lpszClassName = CLASS;
    RegisterClassW(&type);
    const HWND window =
        CreateWindowExW(0, CLASS, L"", 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr,
                        type.hInstance, nullptr);
    // ponytail: Alt+` is taken system-wide; make it configurable if another app
    // needs it.
    if (!window || !RegisterHotKey(window, 1, MOD_ALT | MOD_NOREPEAT, VK_OEM_3))
      std::fprintf(stderr, "Alt+` is unavailable: %lu\n", GetLastError());
    MSG message;
    while (GetMessageW(&message, nullptr, 0, 0) > 0)
      DispatchMessageW(&message);
    CoUninitialize();
  }).detach();
}

// Centre the frameless wheel on the pointer, in physical pixels, kept on
// screen.
extern "C" void wheel_win_place(const wchar_t *title) {
  // Qt appends " - <app name>" to window titles, so match the prefix.
  HWND window = nullptr;
  DWORD process = 0;
  wchar_t text[256];
  while ((window = FindWindowExW(nullptr, window, nullptr, nullptr))) {
    GetWindowThreadProcessId(window, &process);
    if (process == GetCurrentProcessId() && GetWindowTextW(window, text, 256) &&
        !wcsncmp(text, title, wcslen(title)))
      break;
  }
  POINT cursor;
  RECT rect;
  MONITORINFO monitor = {sizeof(MONITORINFO)};
  if (!window || !GetCursorPos(&cursor) || !GetWindowRect(window, &rect) ||
      !GetMonitorInfoW(MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST),
                       &monitor))
    return;
  const RECT &area = monitor.rcWork;
  const LONG w = rect.right - rect.left, h = rect.bottom - rect.top;
  const LONG x = max(area.left, min(cursor.x - w / 2, area.right - w));
  const LONG y = max(area.top, min(cursor.y - h / 2, area.bottom - h));
  SetWindowPos(window, HWND_TOPMOST, x, y, 0, 0, SWP_NOSIZE);
  SetForegroundWindow(window);
}
