#include "blackbox/crash_file.h"

#include <winsock2.h>
#include <windows.h>

#include <atomic>
#include <cstring>

namespace blackbox_plugin {

namespace {

constexpr size_t kContextCapacity = 16384;
constexpr size_t kLineCapacity = 20000;

HANDLE file = INVALID_HANDLE_VALUE;
bool is_installed = false;
char contexts[2][kContextCapacity];
size_t context_lengths[2] = {0, 0};
std::atomic<int> active_context{0};
char line[kLineCapacity];
LPTOP_LEVEL_EXCEPTION_FILTER previous_filter = nullptr;

size_t Append(size_t length, const char* text, size_t count) {
  if (count > kLineCapacity - length) count = kLineCapacity - length;
  memcpy(line + length, text, count);
  return length + count;
}

size_t AppendText(size_t length, const char* text) {
  return Append(length, text, strlen(text));
}

size_t AppendNumber(size_t length, unsigned long long value) {
  char digits[24];
  size_t count = 0;
  do {
    digits[count++] = static_cast<char>('0' + value % 10);
    value /= 10;
  } while (value > 0 && count < sizeof(digits));
  for (size_t index = 0; index < count && length < kLineCapacity; index++) {
    line[length++] = digits[count - 1 - index];
  }
  return length;
}

const char* NameOf(DWORD code) {
  switch (code) {
    case EXCEPTION_ACCESS_VIOLATION:
      return "EXCEPTION_ACCESS_VIOLATION";
    case EXCEPTION_STACK_OVERFLOW:
      return "EXCEPTION_STACK_OVERFLOW";
    case EXCEPTION_ILLEGAL_INSTRUCTION:
      return "EXCEPTION_ILLEGAL_INSTRUCTION";
    case EXCEPTION_INT_DIVIDE_BY_ZERO:
      return "EXCEPTION_INT_DIVIDE_BY_ZERO";
    case EXCEPTION_IN_PAGE_ERROR:
      return "EXCEPTION_IN_PAGE_ERROR";
    case EXCEPTION_BREAKPOINT:
      return "EXCEPTION_BREAKPOINT";
    default:
      return "EXCEPTION";
  }
}

unsigned long long NowMilliseconds() {
  FILETIME now;
  GetSystemTimeAsFileTime(&now);
  ULARGE_INTEGER ticks;
  ticks.LowPart = now.dwLowDateTime;
  ticks.HighPart = now.dwHighDateTime;
  return (ticks.QuadPart - 116444736000000000ULL) / 10000ULL;
}

LONG WINAPI Handle(EXCEPTION_POINTERS* pointers) {
  if (file != INVALID_HANDLE_VALUE && pointers != nullptr && pointers->ExceptionRecord != nullptr) {
    size_t length = 0;
    length = AppendText(length, "{\"kind\":\"signal\",\"type\":\"");
    length = AppendText(length, NameOf(pointers->ExceptionRecord->ExceptionCode));
    length = AppendText(length, "\",\"time\":");
    length = AppendNumber(length, NowMilliseconds());
    length = AppendText(length, ",\"platform\":\"windows\",\"context\":");
    const int active = active_context.load();
    length = Append(length, contexts[active], context_lengths[active]);
    length = AppendText(length, "}\n");
    LARGE_INTEGER end;
    end.QuadPart = 0;
    SetFilePointerEx(file, end, nullptr, FILE_END);
    DWORD written = 0;
    WriteFile(file, line, static_cast<DWORD>(length), &written, nullptr);
    FlushFileBuffers(file);
  }
  return previous_filter != nullptr ? previous_filter(pointers) : EXCEPTION_CONTINUE_SEARCH;
}

std::wstring FolderPath() {
  wchar_t data[MAX_PATH];
  DWORD length = GetEnvironmentVariableW(L"LOCALAPPDATA", data, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) return L"";
  wchar_t module[MAX_PATH];
  DWORD module_length = GetModuleFileNameW(nullptr, module, MAX_PATH);
  std::wstring name = L"fiber_app";
  if (module_length > 0 && module_length < MAX_PATH) {
    std::wstring full(module, module_length);
    size_t slash = full.find_last_of(L"\\/");
    size_t dot = full.find_last_of(L'.');
    std::wstring base = full.substr(slash == std::wstring::npos ? 0 : slash + 1);
    if (dot != std::wstring::npos && dot > slash) base = full.substr(slash + 1, dot - slash - 1);
    if (!base.empty()) name = base;
  }
  std::wstring folder = std::wstring(data, length) + L"\\" + name;
  CreateDirectoryW(folder.c_str(), nullptr);
  folder += L"\\fiber_blackbox";
  CreateDirectoryW(folder.c_str(), nullptr);
  return folder;
}

}

void InstallCrashFile() {
  if (is_installed) return;
  is_installed = true;
  std::wstring folder = FolderPath();
  if (!folder.empty()) {
    std::wstring path = folder + L"\\pending.log";
    file = CreateFileW(path.c_str(), FILE_APPEND_DATA | GENERIC_READ | GENERIC_WRITE,
                       FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  }
  KeepCrashContext("{}");
  previous_filter = SetUnhandledExceptionFilter(Handle);
}

void KeepCrashContext(const std::string& context) {
  const int next = active_context.load() == 0 ? 1 : 0;
  size_t length = context.size() > kContextCapacity ? kContextCapacity : context.size();
  memcpy(contexts[next], context.data(), length);
  context_lengths[next] = length;
  active_context.store(next);
}

std::optional<std::string> TakePendingCrashes() {
  if (file == INVALID_HANDLE_VALUE) return std::nullopt;
  LARGE_INTEGER size;
  if (!GetFileSizeEx(file, &size) || size.QuadPart == 0) return std::nullopt;
  std::string text(static_cast<size_t>(size.QuadPart), '\0');
  LARGE_INTEGER start;
  start.QuadPart = 0;
  SetFilePointerEx(file, start, nullptr, FILE_BEGIN);
  DWORD read = 0;
  if (!ReadFile(file, text.data(), static_cast<DWORD>(text.size()), &read, nullptr)) return std::nullopt;
  text.resize(read);
  SetFilePointerEx(file, start, nullptr, FILE_BEGIN);
  SetEndOfFile(file);
  return text.empty() ? std::nullopt : std::optional<std::string>(text);
}

}
