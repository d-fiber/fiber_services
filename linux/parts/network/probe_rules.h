#ifndef FLUTTER_PLUGIN_DAEMON_PROBE_RULES_H_
#define FLUTTER_PLUGIN_DAEMON_PROBE_RULES_H_

#include <gio/gio.h>

typedef enum {
  DAEMON_PROBE_VERDICT_NONE = 0,
  DAEMON_PROBE_VERDICT_ONLINE = 1,
  DAEMON_PROBE_VERDICT_CAPTIVE = 2,
  DAEMON_PROBE_VERDICT_FAILED = 3,
} DaemonProbeVerdict;

typedef struct {
  gboolean is_secure;
  guint16 default_port;
  gchar* authority;
  gchar* path;
  gchar* expected_body;
} DaemonProbeTarget;

DaemonProbeTarget* daemon_probe_target_new(const gchar* url, gint64 nonce);

void daemon_probe_target_free(DaemonProbeTarget* target);

G_DEFINE_AUTOPTR_CLEANUP_FUNC(DaemonProbeTarget, daemon_probe_target_free)

gchar* daemon_probe_request(const DaemonProbeTarget* target);

DaemonProbeVerdict daemon_probe_verdict_from_response(
    const gchar* response,
    const gchar* expected_body);

DaemonProbeVerdict daemon_probe_verdict_from_error(const GError* error);

guint daemon_probe_backoff_seconds(guint attempt);

#endif
