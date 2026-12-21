#include "blackbox/blackbox_plugin.h"

#include "blackbox/bridge/crash.g.h"
#include "blackbox/crash_file.h"

static BlackboxCrashCrashHostApiTakePendingResponse* host_take_pending(gpointer user_data) {
  g_autofree gchar* pending = blackbox_crash_file_take_pending();
  return blackbox_crash_crash_host_api_take_pending_response_new(pending);
}

static BlackboxCrashCrashHostApiKeepContextResponse* host_keep_context(const gchar* context, gpointer user_data) {
  blackbox_crash_file_keep_context(context);
  return blackbox_crash_crash_host_api_keep_context_response_new();
}

static const BlackboxCrashCrashHostApiVTable kCrashHostApiVTable = {
    host_take_pending,
    host_keep_context,
};

void blackbox_plugin_register_with_registrar(FlPluginRegistrar* registrar) {
  blackbox_crash_file_install();
  blackbox_crash_crash_host_api_set_method_handlers(fl_plugin_registrar_get_messenger(registrar), nullptr,
                                                    &kCrashHostApiVTable, nullptr, nullptr);
}
