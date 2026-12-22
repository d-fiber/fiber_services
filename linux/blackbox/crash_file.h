#ifndef FLUTTER_PLUGIN_BLACKBOX_CRASH_FILE_H_
#define FLUTTER_PLUGIN_BLACKBOX_CRASH_FILE_H_

#include <glib.h>

void blackbox_crash_file_install();

void blackbox_crash_file_keep_context(const gchar* context);

gchar* blackbox_crash_file_take_pending();

#endif
