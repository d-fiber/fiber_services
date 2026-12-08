#ifndef PIGEON_IDENTITY_G_H_
#define PIGEON_IDENTITY_G_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

G_DECLARE_FINAL_TYPE(DaemonIdentityAppMessage, daemon_identity_app_message, DAEMON_IDENTITY, APP_MESSAGE, GObject)

DaemonIdentityAppMessage* daemon_identity_app_message_new(const gchar* name, const gchar* package_name, const gchar* version, const gchar* build_number, gboolean* is_sandboxed, gboolean* is_elevated);

const gchar* daemon_identity_app_message_get_name(DaemonIdentityAppMessage* object);

const gchar* daemon_identity_app_message_get_package_name(DaemonIdentityAppMessage* object);

const gchar* daemon_identity_app_message_get_version(DaemonIdentityAppMessage* object);

const gchar* daemon_identity_app_message_get_build_number(DaemonIdentityAppMessage* object);

gboolean* daemon_identity_app_message_get_is_sandboxed(DaemonIdentityAppMessage* object);

gboolean* daemon_identity_app_message_get_is_elevated(DaemonIdentityAppMessage* object);

gboolean daemon_identity_app_message_equals(DaemonIdentityAppMessage* a, DaemonIdentityAppMessage* b);

guint daemon_identity_app_message_hash(DaemonIdentityAppMessage* object);

gchar* daemon_identity_app_message_to_string(DaemonIdentityAppMessage* object);

G_DECLARE_FINAL_TYPE(DaemonIdentityHardwareMessage, daemon_identity_hardware_message, DAEMON_IDENTITY, HARDWARE_MESSAGE, GObject)

DaemonIdentityHardwareMessage* daemon_identity_hardware_message_new(const gchar* manufacturer, const gchar* model, const gchar* os_name, const gchar* os_version, gboolean* has_haptics);

const gchar* daemon_identity_hardware_message_get_manufacturer(DaemonIdentityHardwareMessage* object);

const gchar* daemon_identity_hardware_message_get_model(DaemonIdentityHardwareMessage* object);

const gchar* daemon_identity_hardware_message_get_os_name(DaemonIdentityHardwareMessage* object);

const gchar* daemon_identity_hardware_message_get_os_version(DaemonIdentityHardwareMessage* object);

gboolean* daemon_identity_hardware_message_get_has_haptics(DaemonIdentityHardwareMessage* object);

gboolean daemon_identity_hardware_message_equals(DaemonIdentityHardwareMessage* a, DaemonIdentityHardwareMessage* b);

guint daemon_identity_hardware_message_hash(DaemonIdentityHardwareMessage* object);

gchar* daemon_identity_hardware_message_to_string(DaemonIdentityHardwareMessage* object);

G_DECLARE_FINAL_TYPE(DaemonIdentityIdentityMessage, daemon_identity_identity_message, DAEMON_IDENTITY, IDENTITY_MESSAGE, GObject)

DaemonIdentityIdentityMessage* daemon_identity_identity_message_new(DaemonIdentityAppMessage* app, DaemonIdentityHardwareMessage* hardware);

DaemonIdentityAppMessage* daemon_identity_identity_message_get_app(DaemonIdentityIdentityMessage* object);

DaemonIdentityHardwareMessage* daemon_identity_identity_message_get_hardware(DaemonIdentityIdentityMessage* object);

gboolean daemon_identity_identity_message_equals(DaemonIdentityIdentityMessage* a, DaemonIdentityIdentityMessage* b);

guint daemon_identity_identity_message_hash(DaemonIdentityIdentityMessage* object);

gchar* daemon_identity_identity_message_to_string(DaemonIdentityIdentityMessage* object);

G_DECLARE_FINAL_TYPE(DaemonIdentityMessageCodec, daemon_identity_message_codec, DAEMON_IDENTITY, MESSAGE_CODEC, FlStandardMessageCodec)

extern const int daemon_identity_app_message_type_id;
extern const int daemon_identity_hardware_message_type_id;
extern const int daemon_identity_identity_message_type_id;

G_DECLARE_FINAL_TYPE(DaemonIdentityIdentityHostApi, daemon_identity_identity_host_api, DAEMON_IDENTITY, IDENTITY_HOST_API, GObject)

G_DECLARE_FINAL_TYPE(DaemonIdentityIdentityHostApiReadResponse, daemon_identity_identity_host_api_read_response, DAEMON_IDENTITY, IDENTITY_HOST_API_READ_RESPONSE, GObject)

DaemonIdentityIdentityHostApiReadResponse* daemon_identity_identity_host_api_read_response_new(DaemonIdentityIdentityMessage* return_value);

DaemonIdentityIdentityHostApiReadResponse* daemon_identity_identity_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details);

typedef struct {
  DaemonIdentityIdentityHostApiReadResponse* (*read)(gpointer user_data);
} DaemonIdentityIdentityHostApiVTable;

void daemon_identity_identity_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonIdentityIdentityHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func);

void daemon_identity_identity_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix);

G_END_DECLS

#endif
