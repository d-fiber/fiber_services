#include "blackbox/crash_file.h"

#include <fcntl.h>
#include <signal.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include <atomic>

namespace {

constexpr size_t kContextCapacity = 16384;
constexpr size_t kLineCapacity = 20000;
constexpr int kWatched[] = {SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGABRT, SIGTRAP};

int descriptor = -1;
gchar* path = nullptr;
bool is_installed = false;
char contexts[2][kContextCapacity];
size_t context_lengths[2] = {0, 0};
std::atomic<int> active_context{0};
char line[kLineCapacity];
struct sigaction previous_actions[NSIG];

size_t Append(size_t length, const char* text, size_t count) {
  if (count > kLineCapacity - length) count = kLineCapacity - length;
  memcpy(line + length, text, count);
  return length + count;
}

size_t AppendText(size_t length, const char* text) {
  return Append(length, text, strlen(text));
}

size_t AppendNumber(size_t length, long long value) {
  char digits[24];
  size_t count = 0;
  if (value < 0) value = 0;
  do {
    digits[count++] = static_cast<char>('0' + value % 10);
    value /= 10;
  } while (value > 0 && count < sizeof(digits));
  for (size_t index = 0; index < count && length < kLineCapacity; index++) {
    line[length++] = digits[count - 1 - index];
  }
  return length;
}

const char* NameOf(int signal) {
  switch (signal) {
    case SIGSEGV:
      return "SIGSEGV";
    case SIGBUS:
      return "SIGBUS";
    case SIGILL:
      return "SIGILL";
    case SIGFPE:
      return "SIGFPE";
    case SIGABRT:
      return "SIGABRT";
    case SIGTRAP:
      return "SIGTRAP";
    default:
      return "SIGNAL";
  }
}

void Handle(int signal, siginfo_t*, void*) {
  if (descriptor >= 0) {
    size_t length = 0;
    length = AppendText(length, "{\"kind\":\"signal\",\"type\":\"");
    length = AppendText(length, NameOf(signal));
    length = AppendText(length, "\",\"time\":");
    struct timespec now;
    clock_gettime(CLOCK_REALTIME, &now);
    length = AppendNumber(length, static_cast<long long>(now.tv_sec) * 1000 + now.tv_nsec / 1000000);
    length = AppendText(length, ",\"platform\":\"linux\",\"context\":");
    const int active = active_context.load();
    length = Append(length, contexts[active], context_lengths[active]);
    length = AppendText(length, "}\n");
    ssize_t written = write(descriptor, line, length);
    (void)written;
  }
  sigaction(signal, &previous_actions[signal], nullptr);
  raise(signal);
}

}

void blackbox_crash_file_install() {
  if (is_installed) return;
  is_installed = true;
  const gchar* name = g_get_prgname();
  g_autofree gchar* folder =
      g_build_filename(g_get_user_data_dir(), name != nullptr ? name : "fiber_app", "fiber_blackbox", nullptr);
  g_mkdir_with_parents(folder, 0755);
  path = g_build_filename(folder, "pending.log", nullptr);
  descriptor = open(path, O_WRONLY | O_CREAT | O_APPEND, 0644);
  blackbox_crash_file_keep_context("{}");
  for (int signal : kWatched) {
    struct sigaction action;
    memset(&action, 0, sizeof(action));
    action.sa_sigaction = Handle;
    action.sa_flags = SA_SIGINFO;
    sigemptyset(&action.sa_mask);
    sigaction(signal, &action, &previous_actions[signal]);
  }
}

void blackbox_crash_file_keep_context(const gchar* context) {
  const int next = active_context.load() == 0 ? 1 : 0;
  size_t length = strlen(context);
  if (length > kContextCapacity) length = kContextCapacity;
  memcpy(contexts[next], context, length);
  context_lengths[next] = length;
  active_context.store(next);
}

gchar* blackbox_crash_file_take_pending() {
  if (path == nullptr || descriptor < 0) return nullptr;
  gchar* text = nullptr;
  gsize length = 0;
  if (!g_file_get_contents(path, &text, &length, nullptr) || length == 0) {
    g_free(text);
    return nullptr;
  }
  if (ftruncate(descriptor, 0) != 0) {
    g_free(text);
    return nullptr;
  }
  return text;
}
