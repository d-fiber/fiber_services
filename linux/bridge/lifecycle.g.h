#ifndef PIGEON_LIFECYCLE_G_H_
#define PIGEON_LIFECYCLE_G_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

G_DECLARE_FINAL_TYPE(DaemonLifecycleMessageCodec, daemon_lifecycle_message_codec, DAEMON_LIFECYCLE, MESSAGE_CODEC, FlStandardMessageCodec)

G_DECLARE_FINAL_TYPE(DaemonLifecycleLifecycleHostApi, daemon_lifecycle_lifecycle_host_api, DAEMON_LIFECYCLE, LIFECYCLE_HOST_API, GObject)

G_DECLARE_FINAL_TYPE(DaemonLifecycleLifecycleHostApiResetResponse, daemon_lifecycle_lifecycle_host_api_reset_response, DAEMON_LIFECYCLE, LIFECYCLE_HOST_API_RESET_RESPONSE, GObject)

DaemonLifecycleLifecycleHostApiResetResponse* daemon_lifecycle_lifecycle_host_api_reset_response_new();

DaemonLifecycleLifecycleHostApiResetResponse* daemon_lifecycle_lifecycle_host_api_reset_response_new_error(const gchar* code, const gchar* message, FlValue* details);

typedef struct {
  DaemonLifecycleLifecycleHostApiResetResponse* (*reset)(gpointer user_data);
} DaemonLifecycleLifecycleHostApiVTable;

void daemon_lifecycle_lifecycle_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonLifecycleLifecycleHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func);

void daemon_lifecycle_lifecycle_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix);

G_END_DECLS

#endif
