#include "daemon/parts/network/probe_rules.h"

#include <cstring>

static const gchar kDefaultProbeAuthority[] = "nmcheck.gnome.org";
static const gchar kDefaultProbePath[] = "/check_network_status.txt";
static const gchar kDefaultProbeExpectedBody[] = "NetworkManager is online";

static const gchar kHttpScheme[] = "http://";
static const gchar kHttpsScheme[] = "https://";
static const guint16 kHttpPort = 80;
static const guint16 kHttpsPort = 443;

static const gchar kNonceParameter[] = "_probe";

static const guint kHttpNoContent = 204;
static const guint kHttpOk = 200;
static const guint kHttpNetworkAuthenticationRequired = 511;

static const guint kBackoffLongestSeconds = 600;
static const guint kBackoffDoublings = 10;

static gboolean url_has_forbidden_character(const gchar* url) {
  for (const gchar* at = url; *at != '\0'; at++) {
    guchar character = static_cast<guchar>(*at);
    if (character <= ' ' || character == 0x7f) {
      return TRUE;
    }
  }
  return FALSE;
}

static gboolean authority_is_valid(const gchar* authority,
                                   guint16 default_port) {
  if (authority[0] == '\0') {
    return FALSE;
  }
  g_autoptr(GError) error = nullptr;
  GSocketConnectable* address =
      g_network_address_parse(authority, default_port, &error);
  if (address == nullptr) {
    return FALSE;
  }
  g_object_unref(address);
  return TRUE;
}

static DaemonProbeTarget* default_probe_target_new() {
  DaemonProbeTarget* target = g_new0(DaemonProbeTarget, 1);
  target->is_secure = FALSE;
  target->default_port = kHttpPort;
  target->authority = g_strdup(kDefaultProbeAuthority);
  target->path = g_strdup(kDefaultProbePath);
  target->expected_body = g_strdup(kDefaultProbeExpectedBody);
  return target;
}

static gchar* path_with_nonce(const gchar* reference, gint64 nonce) {
  const gchar* fragment = strchr(reference, '#');
  g_autofree gchar* path =
      fragment != nullptr ? g_strndup(reference, fragment - reference)
                          : g_strdup(reference);
  const gchar* prefix = path[0] == '/' ? "" : "/";
  const gchar* separator = strchr(path, '?') != nullptr ? "&" : "?";
  return g_strdup_printf("%s%s%s%s=%" G_GINT64_FORMAT, prefix, path,
                         separator, kNonceParameter, nonce);
}

DaemonProbeTarget* daemon_probe_target_new(const gchar* url, gint64 nonce) {
  if (url == nullptr) {
    return default_probe_target_new();
  }
  if (url_has_forbidden_character(url)) {
    return nullptr;
  }
  gboolean is_secure;
  const gchar* rest;
  if (g_ascii_strncasecmp(url, kHttpsScheme, strlen(kHttpsScheme)) == 0) {
    is_secure = TRUE;
    rest = url + strlen(kHttpsScheme);
  } else if (g_ascii_strncasecmp(url, kHttpScheme, strlen(kHttpScheme)) ==
             0) {
    is_secure = FALSE;
    rest = url + strlen(kHttpScheme);
  } else {
    return nullptr;
  }
  const gchar* authority_end = strpbrk(rest, "/?#");
  g_autofree gchar* authority_with_user =
      authority_end != nullptr ? g_strndup(rest, authority_end - rest)
                               : g_strdup(rest);
  const gchar* user_end = strrchr(authority_with_user, '@');
  const gchar* authority =
      user_end != nullptr ? user_end + 1 : authority_with_user;
  guint16 default_port = is_secure ? kHttpsPort : kHttpPort;
  if (!authority_is_valid(authority, default_port)) {
    return nullptr;
  }
  DaemonProbeTarget* target = g_new0(DaemonProbeTarget, 1);
  target->is_secure = is_secure;
  target->default_port = default_port;
  target->authority = g_strdup(authority);
  target->path = path_with_nonce(
      authority_end != nullptr && *authority_end != '#' ? authority_end : "/",
      nonce);
  target->expected_body = nullptr;
  return target;
}

void daemon_probe_target_free(DaemonProbeTarget* target) {
  if (target == nullptr) {
    return;
  }
  g_free(target->authority);
  g_free(target->path);
  g_free(target->expected_body);
  g_free(target);
}

gchar* daemon_probe_request(const DaemonProbeTarget* target) {
  return g_strdup_printf(
      "GET %s HTTP/1.0\r\n"
      "Host: %s\r\n"
      "Accept: */*\r\n"
      "Cache-Control: no-cache\r\n"
      "Pragma: no-cache\r\n"
      "Connection: close\r\n"
      "\r\n",
      target->path, target->authority);
}

static gboolean text_is_blank(const gchar* text) {
  for (const gchar* at = text; *at != '\0'; at++) {
    if (!g_ascii_isspace(*at)) {
      return FALSE;
    }
  }
  return TRUE;
}

static gboolean status_from_response(const gchar* response, guint* status) {
  if (response == nullptr || !g_str_has_prefix(response, "HTTP/1.")) {
    return FALSE;
  }
  const gchar* space = strchr(response, ' ');
  if (space == nullptr || !g_ascii_isdigit(space[1]) ||
      !g_ascii_isdigit(space[2]) || !g_ascii_isdigit(space[3])) {
    return FALSE;
  }
  *status = static_cast<guint>((space[1] - '0') * 100 + (space[2] - '0') * 10 +
                               (space[3] - '0'));
  return TRUE;
}

DaemonProbeVerdict daemon_probe_verdict_from_response(
    const gchar* response,
    const gchar* expected_body) {
  guint status = 0;
  if (!status_from_response(response, &status)) {
    return DAEMON_PROBE_VERDICT_FAILED;
  }
  if (status == kHttpNoContent) {
    return DAEMON_PROBE_VERDICT_ONLINE;
  }
  if ((status >= 300 && status < 400) ||
      status == kHttpNetworkAuthenticationRequired) {
    return DAEMON_PROBE_VERDICT_CAPTIVE;
  }
  if (status != kHttpOk) {
    return DAEMON_PROBE_VERDICT_ONLINE;
  }
  const gchar* header_end = strstr(response, "\r\n\r\n");
  if (header_end == nullptr) {
    return DAEMON_PROBE_VERDICT_CAPTIVE;
  }
  const gchar* body = header_end + 4;
  if (expected_body != nullptr) {
    return strstr(body, expected_body) != nullptr
               ? DAEMON_PROBE_VERDICT_ONLINE
               : DAEMON_PROBE_VERDICT_CAPTIVE;
  }
  return text_is_blank(body) ? DAEMON_PROBE_VERDICT_ONLINE
                             : DAEMON_PROBE_VERDICT_CAPTIVE;
}

DaemonProbeVerdict daemon_probe_verdict_from_error(const GError* error) {
  if (error == nullptr) {
    return DAEMON_PROBE_VERDICT_FAILED;
  }
  if (error->domain == G_TLS_ERROR ||
      g_error_matches(error, G_IO_ERROR, G_IO_ERROR_NOT_SUPPORTED)) {
    return DAEMON_PROBE_VERDICT_NONE;
  }
  return DAEMON_PROBE_VERDICT_FAILED;
}

guint daemon_probe_backoff_seconds(guint attempt) {
  if (attempt >= kBackoffDoublings) {
    return kBackoffLongestSeconds;
  }
  return MIN(1u << attempt, kBackoffLongestSeconds);
}
