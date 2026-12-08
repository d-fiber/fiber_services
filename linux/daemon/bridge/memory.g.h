#ifndef PIGEON_MEMORY_G_H_
#define PIGEON_MEMORY_G_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

typedef enum {
  DAEMON_MEMORY_PRESSURE_MESSAGE_NORMAL = 0,
  DAEMON_MEMORY_PRESSURE_MESSAGE_WARNING = 1,
  DAEMON_MEMORY_PRESSURE_MESSAGE_CRITICAL = 2
} DaemonMemoryMemoryPressureMessage;

G_DECLARE_FINAL_TYPE(DaemonMemoryMemoryMessage, daemon_memory_memory_message, DAEMON_MEMORY, MEMORY_MESSAGE, GObject)

DaemonMemoryMemoryMessage* daemon_memory_memory_message_new(int64_t total_bytes, int64_t* available_bytes, DaemonMemoryMemoryPressureMessage* pressure);

int64_t daemon_memory_memory_message_get_total_bytes(DaemonMemoryMemoryMessage* object);

int64_t* daemon_memory_memory_message_get_available_bytes(DaemonMemoryMemoryMessage* object);

DaemonMemoryMemoryPressureMessage* daemon_memory_memory_message_get_pressure(DaemonMemoryMemoryMessage* object);

gboolean daemon_memory_memory_message_equals(DaemonMemoryMemoryMessage* a, DaemonMemoryMemoryMessage* b);

guint daemon_memory_memory_message_hash(DaemonMemoryMemoryMessage* object);

gchar* daemon_memory_memory_message_to_string(DaemonMemoryMemoryMessage* object);

G_DECLARE_FINAL_TYPE(DaemonMemoryMessageCodec, daemon_memory_message_codec, DAEMON_MEMORY, MESSAGE_CODEC, FlStandardMessageCodec)

extern const int daemon_memory_memory_pressure_message_type_id;
extern const int daemon_memory_memory_message_type_id;

G_DECLARE_FINAL_TYPE(DaemonMemoryMemoryHostApi, daemon_memory_memory_host_api, DAEMON_MEMORY, MEMORY_HOST_API, GObject)

G_DECLARE_FINAL_TYPE(DaemonMemoryMemoryHostApiReadResponse, daemon_memory_memory_host_api_read_response, DAEMON_MEMORY, MEMORY_HOST_API_READ_RESPONSE, GObject)

DaemonMemoryMemoryHostApiReadResponse* daemon_memory_memory_host_api_read_response_new(DaemonMemoryMemoryMessage* return_value);

DaemonMemoryMemoryHostApiReadResponse* daemon_memory_memory_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details);

G_DECLARE_FINAL_TYPE(DaemonMemoryMemoryHostApiListenResponse, daemon_memory_memory_host_api_listen_response, DAEMON_MEMORY, MEMORY_HOST_API_LISTEN_RESPONSE, GObject)

DaemonMemoryMemoryHostApiListenResponse* daemon_memory_memory_host_api_listen_response_new(DaemonMemoryMemoryMessage* return_value);

DaemonMemoryMemoryHostApiListenResponse* daemon_memory_memory_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details);

typedef struct {
  DaemonMemoryMemoryHostApiReadResponse* (*read)(gpointer user_data);
  DaemonMemoryMemoryHostApiListenResponse* (*listen)(gboolean is_listening, gpointer user_data);
} DaemonMemoryMemoryHostApiVTable;

void daemon_memory_memory_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonMemoryMemoryHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func);

void daemon_memory_memory_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix);

G_DECLARE_FINAL_TYPE(DaemonMemoryMemoryFlutterApiChangedResponse, daemon_memory_memory_flutter_api_changed_response, DAEMON_MEMORY, MEMORY_FLUTTER_API_CHANGED_RESPONSE, GObject)

gboolean daemon_memory_memory_flutter_api_changed_response_is_error(DaemonMemoryMemoryFlutterApiChangedResponse* response);

const gchar* daemon_memory_memory_flutter_api_changed_response_get_error_code(DaemonMemoryMemoryFlutterApiChangedResponse* response);

const gchar* daemon_memory_memory_flutter_api_changed_response_get_error_message(DaemonMemoryMemoryFlutterApiChangedResponse* response);

FlValue* daemon_memory_memory_flutter_api_changed_response_get_error_details(DaemonMemoryMemoryFlutterApiChangedResponse* response);

G_DECLARE_FINAL_TYPE(DaemonMemoryMemoryFlutterApi, daemon_memory_memory_flutter_api, DAEMON_MEMORY, MEMORY_FLUTTER_API, GObject)

DaemonMemoryMemoryFlutterApi* daemon_memory_memory_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix);

void daemon_memory_memory_flutter_api_changed(DaemonMemoryMemoryFlutterApi* api, DaemonMemoryMemoryMessage* value, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data);

DaemonMemoryMemoryFlutterApiChangedResponse* daemon_memory_memory_flutter_api_changed_finish(DaemonMemoryMemoryFlutterApi* api, GAsyncResult* result, GError** error);

G_END_DECLS

#endif
