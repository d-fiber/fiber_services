#ifndef PIGEON_REGION_G_H_
#define PIGEON_REGION_G_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

G_DECLARE_FINAL_TYPE(DaemonRegionRegionMessage, daemon_region_region_message, DAEMON_REGION, REGION_MESSAGE, GObject)

DaemonRegionRegionMessage* daemon_region_region_message_new(const gchar* time_zone_id);

const gchar* daemon_region_region_message_get_time_zone_id(DaemonRegionRegionMessage* object);

gboolean daemon_region_region_message_equals(DaemonRegionRegionMessage* a, DaemonRegionRegionMessage* b);

guint daemon_region_region_message_hash(DaemonRegionRegionMessage* object);

gchar* daemon_region_region_message_to_string(DaemonRegionRegionMessage* object);

G_DECLARE_FINAL_TYPE(DaemonRegionMessageCodec, daemon_region_message_codec, DAEMON_REGION, MESSAGE_CODEC, FlStandardMessageCodec)

extern const int daemon_region_region_message_type_id;

G_DECLARE_FINAL_TYPE(DaemonRegionRegionHostApi, daemon_region_region_host_api, DAEMON_REGION, REGION_HOST_API, GObject)

G_DECLARE_FINAL_TYPE(DaemonRegionRegionHostApiReadResponse, daemon_region_region_host_api_read_response, DAEMON_REGION, REGION_HOST_API_READ_RESPONSE, GObject)

DaemonRegionRegionHostApiReadResponse* daemon_region_region_host_api_read_response_new(DaemonRegionRegionMessage* return_value);

DaemonRegionRegionHostApiReadResponse* daemon_region_region_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details);

G_DECLARE_FINAL_TYPE(DaemonRegionRegionHostApiListenResponse, daemon_region_region_host_api_listen_response, DAEMON_REGION, REGION_HOST_API_LISTEN_RESPONSE, GObject)

DaemonRegionRegionHostApiListenResponse* daemon_region_region_host_api_listen_response_new(DaemonRegionRegionMessage* return_value);

DaemonRegionRegionHostApiListenResponse* daemon_region_region_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details);

typedef struct {
  DaemonRegionRegionHostApiReadResponse* (*read)(gpointer user_data);
  DaemonRegionRegionHostApiListenResponse* (*listen)(gboolean is_listening, gpointer user_data);
} DaemonRegionRegionHostApiVTable;

void daemon_region_region_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonRegionRegionHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func);

void daemon_region_region_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix);

G_DECLARE_FINAL_TYPE(DaemonRegionRegionFlutterApiChangedResponse, daemon_region_region_flutter_api_changed_response, DAEMON_REGION, REGION_FLUTTER_API_CHANGED_RESPONSE, GObject)

gboolean daemon_region_region_flutter_api_changed_response_is_error(DaemonRegionRegionFlutterApiChangedResponse* response);

const gchar* daemon_region_region_flutter_api_changed_response_get_error_code(DaemonRegionRegionFlutterApiChangedResponse* response);

const gchar* daemon_region_region_flutter_api_changed_response_get_error_message(DaemonRegionRegionFlutterApiChangedResponse* response);

FlValue* daemon_region_region_flutter_api_changed_response_get_error_details(DaemonRegionRegionFlutterApiChangedResponse* response);

G_DECLARE_FINAL_TYPE(DaemonRegionRegionFlutterApi, daemon_region_region_flutter_api, DAEMON_REGION, REGION_FLUTTER_API, GObject)

DaemonRegionRegionFlutterApi* daemon_region_region_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix);

void daemon_region_region_flutter_api_changed(DaemonRegionRegionFlutterApi* api, DaemonRegionRegionMessage* value, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data);

DaemonRegionRegionFlutterApiChangedResponse* daemon_region_region_flutter_api_changed_finish(DaemonRegionRegionFlutterApi* api, GAsyncResult* result, GError** error);

G_END_DECLS

#endif
