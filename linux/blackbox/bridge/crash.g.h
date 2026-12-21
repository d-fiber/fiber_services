#ifndef PIGEON_CRASH_G_H_
#define PIGEON_CRASH_G_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

G_DECLARE_FINAL_TYPE(BlackboxCrashMessageCodec, blackbox_crash_message_codec, BLACKBOX_CRASH, MESSAGE_CODEC, FlStandardMessageCodec)

G_DECLARE_FINAL_TYPE(BlackboxCrashCrashHostApi, blackbox_crash_crash_host_api, BLACKBOX_CRASH, CRASH_HOST_API, GObject)

G_DECLARE_FINAL_TYPE(BlackboxCrashCrashHostApiTakePendingResponse, blackbox_crash_crash_host_api_take_pending_response, BLACKBOX_CRASH, CRASH_HOST_API_TAKE_PENDING_RESPONSE, GObject)

BlackboxCrashCrashHostApiTakePendingResponse* blackbox_crash_crash_host_api_take_pending_response_new(const gchar* return_value);

BlackboxCrashCrashHostApiTakePendingResponse* blackbox_crash_crash_host_api_take_pending_response_new_error(const gchar* code, const gchar* message, FlValue* details);

G_DECLARE_FINAL_TYPE(BlackboxCrashCrashHostApiKeepContextResponse, blackbox_crash_crash_host_api_keep_context_response, BLACKBOX_CRASH, CRASH_HOST_API_KEEP_CONTEXT_RESPONSE, GObject)

BlackboxCrashCrashHostApiKeepContextResponse* blackbox_crash_crash_host_api_keep_context_response_new();

BlackboxCrashCrashHostApiKeepContextResponse* blackbox_crash_crash_host_api_keep_context_response_new_error(const gchar* code, const gchar* message, FlValue* details);

typedef struct {
  BlackboxCrashCrashHostApiTakePendingResponse* (*take_pending)(gpointer user_data);
  BlackboxCrashCrashHostApiKeepContextResponse* (*keep_context)(const gchar* context, gpointer user_data);
} BlackboxCrashCrashHostApiVTable;

void blackbox_crash_crash_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const BlackboxCrashCrashHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func);

void blackbox_crash_crash_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix);

G_END_DECLS

#endif
