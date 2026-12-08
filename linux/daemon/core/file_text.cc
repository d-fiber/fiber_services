#include "daemon/core/file_text.h"

gchar* daemon_file_text(const gchar* path) {
  gchar* contents = nullptr;
  if (!g_file_get_contents(path, &contents, nullptr, nullptr)) {
    return nullptr;
  }
  g_strstrip(contents);
  if (contents[0] == '\0') {
    g_free(contents);
    return nullptr;
  }
  return contents;
}
