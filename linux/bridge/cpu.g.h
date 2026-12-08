#ifndef PIGEON_CPU_G_H_
#define PIGEON_CPU_G_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

typedef enum {
  DAEMON_CPU_ARCHITECTURE_MESSAGE_ARM64 = 0,
  DAEMON_CPU_ARCHITECTURE_MESSAGE_X64 = 1,
  DAEMON_CPU_ARCHITECTURE_MESSAGE_X86 = 2,
  DAEMON_CPU_ARCHITECTURE_MESSAGE_ARM = 3,
  DAEMON_CPU_ARCHITECTURE_MESSAGE_OTHER = 4
} DaemonCpuCpuArchitectureMessage;

G_DECLARE_FINAL_TYPE(DaemonCpuCpuMessage, daemon_cpu_cpu_message, DAEMON_CPU, CPU_MESSAGE, GObject)

DaemonCpuCpuMessage* daemon_cpu_cpu_message_new(int64_t cores, const gchar* model, DaemonCpuCpuArchitectureMessage architecture, double* load);

int64_t daemon_cpu_cpu_message_get_cores(DaemonCpuCpuMessage* object);

const gchar* daemon_cpu_cpu_message_get_model(DaemonCpuCpuMessage* object);

DaemonCpuCpuArchitectureMessage daemon_cpu_cpu_message_get_architecture(DaemonCpuCpuMessage* object);

double* daemon_cpu_cpu_message_get_load(DaemonCpuCpuMessage* object);

gboolean daemon_cpu_cpu_message_equals(DaemonCpuCpuMessage* a, DaemonCpuCpuMessage* b);

guint daemon_cpu_cpu_message_hash(DaemonCpuCpuMessage* object);

gchar* daemon_cpu_cpu_message_to_string(DaemonCpuCpuMessage* object);

G_DECLARE_FINAL_TYPE(DaemonCpuMessageCodec, daemon_cpu_message_codec, DAEMON_CPU, MESSAGE_CODEC, FlStandardMessageCodec)

extern const int daemon_cpu_cpu_architecture_message_type_id;
extern const int daemon_cpu_cpu_message_type_id;

G_DECLARE_FINAL_TYPE(DaemonCpuCpuHostApi, daemon_cpu_cpu_host_api, DAEMON_CPU, CPU_HOST_API, GObject)

G_DECLARE_FINAL_TYPE(DaemonCpuCpuHostApiReadResponse, daemon_cpu_cpu_host_api_read_response, DAEMON_CPU, CPU_HOST_API_READ_RESPONSE, GObject)

DaemonCpuCpuHostApiReadResponse* daemon_cpu_cpu_host_api_read_response_new(DaemonCpuCpuMessage* return_value);

DaemonCpuCpuHostApiReadResponse* daemon_cpu_cpu_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details);

G_DECLARE_FINAL_TYPE(DaemonCpuCpuHostApiListenResponse, daemon_cpu_cpu_host_api_listen_response, DAEMON_CPU, CPU_HOST_API_LISTEN_RESPONSE, GObject)

DaemonCpuCpuHostApiListenResponse* daemon_cpu_cpu_host_api_listen_response_new(DaemonCpuCpuMessage* return_value);

DaemonCpuCpuHostApiListenResponse* daemon_cpu_cpu_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details);

typedef struct {
  DaemonCpuCpuHostApiReadResponse* (*read)(gpointer user_data);
  DaemonCpuCpuHostApiListenResponse* (*listen)(gboolean is_listening, gpointer user_data);
} DaemonCpuCpuHostApiVTable;

void daemon_cpu_cpu_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonCpuCpuHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func);

void daemon_cpu_cpu_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix);

G_DECLARE_FINAL_TYPE(DaemonCpuCpuFlutterApiChangedResponse, daemon_cpu_cpu_flutter_api_changed_response, DAEMON_CPU, CPU_FLUTTER_API_CHANGED_RESPONSE, GObject)

gboolean daemon_cpu_cpu_flutter_api_changed_response_is_error(DaemonCpuCpuFlutterApiChangedResponse* response);

const gchar* daemon_cpu_cpu_flutter_api_changed_response_get_error_code(DaemonCpuCpuFlutterApiChangedResponse* response);

const gchar* daemon_cpu_cpu_flutter_api_changed_response_get_error_message(DaemonCpuCpuFlutterApiChangedResponse* response);

FlValue* daemon_cpu_cpu_flutter_api_changed_response_get_error_details(DaemonCpuCpuFlutterApiChangedResponse* response);

G_DECLARE_FINAL_TYPE(DaemonCpuCpuFlutterApi, daemon_cpu_cpu_flutter_api, DAEMON_CPU, CPU_FLUTTER_API, GObject)

DaemonCpuCpuFlutterApi* daemon_cpu_cpu_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix);

void daemon_cpu_cpu_flutter_api_changed(DaemonCpuCpuFlutterApi* api, DaemonCpuCpuMessage* value, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data);

DaemonCpuCpuFlutterApiChangedResponse* daemon_cpu_cpu_flutter_api_changed_finish(DaemonCpuCpuFlutterApi* api, GAsyncResult* result, GError** error);

G_END_DECLS

#endif
