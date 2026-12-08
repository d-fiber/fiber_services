#ifndef FLUTTER_PLUGIN_DAEMON_DEVICE_INFO_H_
#define FLUTTER_PLUGIN_DAEMON_DEVICE_INFO_H_

#include <glib.h>

#include "daemon/bridge/identity.g.h"

gchar* daemon_json_string_member(const gchar* json, const gchar* name);

gboolean daemon_snap_yaml_is_classic(const gchar* contents);

gboolean daemon_is_sandboxed();

DaemonIdentityAppMessage* daemon_app_message_from_version_json(
    const gchar* json,
    const gchar* executable_name);

gchar* daemon_os_release_value(const gchar* contents, const gchar* key);

DaemonIdentityAppMessage* daemon_app_message_read();

DaemonIdentityHardwareMessage* daemon_hardware_message_read();

#endif
