#include "daemon/identity/device_info.h"

#include <sys/utsname.h>
#include <unistd.h>

#include <cstring>

#include "daemon/core/file_text.h"

static const gchar kExecutableLink[] = "/proc/self/exe";

static const gchar kDmiVendorPath[] = "/sys/class/dmi/id/sys_vendor";
static const gchar kDmiProductPath[] = "/sys/class/dmi/id/product_name";

static const gchar kDeviceTreeModelPath[] = "/proc/device-tree/model";

static const gchar kOsReleasePath[] = "/etc/os-release";
static const gchar kFallbackOsReleasePath[] = "/usr/lib/os-release";

static const gchar kDefaultOsName[] = "Linux";

static const gchar kFlatpakIdVariable[] = "FLATPAK_ID";
static const gchar kFlatpakInfoPath[] = "/.flatpak-info";
static const gchar kSnapVariable[] = "SNAP";
static const gchar kSnapConfinementKey[] = "confinement";
static const gchar kSnapClassicConfinement[] = "classic";

static const gunichar kReplacementCharacter = 0xFFFD;

static void json_skip_space(const gchar** at) {
  while (**at == ' ' || **at == '\t' || **at == '\n' || **at == '\r') {
    (*at)++;
  }
}

static gboolean json_read_hex4(const gchar** at, gunichar* value) {
  gunichar result = 0;
  for (int index = 0; index < 4; index++) {
    gint digit = g_ascii_xdigit_value((*at)[index]);
    if (digit < 0) {
      return FALSE;
    }
    result = result * 16 + static_cast<gunichar>(digit);
  }
  *at += 4;
  *value = result;
  return TRUE;
}

static gboolean json_read_unicode_escape(const gchar** at,
                                         gunichar* character) {
  gunichar unit = 0;
  if (!json_read_hex4(at, &unit)) {
    return FALSE;
  }
  if (unit >= 0xD800 && unit <= 0xDBFF) {
    if ((*at)[0] == '\\' && (*at)[1] == 'u') {
      const gchar* next = *at + 2;
      gunichar low = 0;
      if (json_read_hex4(&next, &low) && low >= 0xDC00 && low <= 0xDFFF) {
        *at = next;
        *character = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00);
        return TRUE;
      }
    }
    *character = kReplacementCharacter;
    return TRUE;
  }
  if ((unit >= 0xDC00 && unit <= 0xDFFF) || unit == 0) {
    *character = kReplacementCharacter;
    return TRUE;
  }
  *character = unit;
  return TRUE;
}

static gboolean json_append_escape(const gchar** at, GString* value) {
  gchar letter = **at;
  if (letter == '\0') {
    return FALSE;
  }
  (*at)++;
  switch (letter) {
    case '"':
    case '\\':
    case '/':
      g_string_append_c(value, letter);
      return TRUE;
    case 'b':
      g_string_append_c(value, '\b');
      return TRUE;
    case 'f':
      g_string_append_c(value, '\f');
      return TRUE;
    case 'n':
      g_string_append_c(value, '\n');
      return TRUE;
    case 'r':
      g_string_append_c(value, '\r');
      return TRUE;
    case 't':
      g_string_append_c(value, '\t');
      return TRUE;
    case 'u': {
      gunichar character = 0;
      if (!json_read_unicode_escape(at, &character)) {
        return FALSE;
      }
      g_string_append_unichar(value, character);
      return TRUE;
    }
    default:
      return FALSE;
  }
}

static gchar* json_read_string(const gchar** at) {
  if (**at != '"') {
    return nullptr;
  }
  (*at)++;
  g_autoptr(GString) value = g_string_new(nullptr);
  while (TRUE) {
    gchar character = **at;
    if (character == '\0' || static_cast<guchar>(character) < 0x20) {
      return nullptr;
    }
    (*at)++;
    if (character == '"') {
      break;
    }
    if (character != '\\') {
      g_string_append_c(value, character);
    } else if (!json_append_escape(at, value)) {
      return nullptr;
    }
  }
  if (!g_utf8_validate(value->str, value->len, nullptr)) {
    return nullptr;
  }
  return g_string_free(static_cast<GString*>(g_steal_pointer(&value)), FALSE);
}

static gboolean json_skip_container(const gchar** at) {
  gsize depth = 0;
  while (**at != '\0') {
    gchar character = **at;
    if (character == '"') {
      g_autofree gchar* text = json_read_string(at);
      if (text == nullptr) {
        return FALSE;
      }
      continue;
    }
    (*at)++;
    if (character == '{' || character == '[') {
      depth++;
    } else if (character == '}' || character == ']') {
      depth--;
      if (depth == 0) {
        return TRUE;
      }
    }
  }
  return FALSE;
}

static gboolean json_skip_value(const gchar** at) {
  if (**at == '"') {
    g_autofree gchar* text = json_read_string(at);
    return text != nullptr;
  }
  if (**at == '{' || **at == '[') {
    return json_skip_container(at);
  }
  const gchar* start = *at;
  while (**at != '\0' && strchr(",}] \t\r\n", **at) == nullptr) {
    (*at)++;
  }
  return *at != start;
}

gchar* daemon_json_string_member(const gchar* json, const gchar* name) {
  if (json == nullptr) {
    return nullptr;
  }
  const gchar* at = json;
  json_skip_space(&at);
  if (*at != '{') {
    return nullptr;
  }
  at++;
  while (TRUE) {
    json_skip_space(&at);
    g_autofree gchar* key = json_read_string(&at);
    if (key == nullptr) {
      return nullptr;
    }
    json_skip_space(&at);
    if (*at != ':') {
      return nullptr;
    }
    at++;
    json_skip_space(&at);
    if (strcmp(key, name) == 0) {
      return json_read_string(&at);
    }
    if (!json_skip_value(&at)) {
      return nullptr;
    }
    json_skip_space(&at);
    if (*at != ',') {
      return nullptr;
    }
    at++;
  }
}

static const gchar* non_empty_or(const gchar* value, const gchar* fallback) {
  return value != nullptr && value[0] != '\0' ? value : fallback;
}

static gboolean environment_has(const gchar* variable) {
  const gchar* value = g_getenv(variable);
  return value != nullptr && value[0] != '\0';
}

gboolean daemon_snap_yaml_is_classic(const gchar* contents) {
  if (contents == nullptr) {
    return FALSE;
  }
  gsize key_length = strlen(kSnapConfinementKey);
  g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
  for (gchar** line = lines; *line != nullptr; line++) {
    const gchar* text = *line;
    if (strncmp(text, kSnapConfinementKey, key_length) != 0 ||
        text[key_length] != ':') {
      continue;
    }
    g_autofree gchar* raw = g_strdup(text + key_length + 1);
    g_strstrip(raw);
    g_autofree gchar* value = g_shell_unquote(raw, nullptr);
    return g_strcmp0(value != nullptr ? value : raw,
                     kSnapClassicConfinement) == 0;
  }
  return FALSE;
}

gboolean daemon_is_sandboxed() {
  if (environment_has(kFlatpakIdVariable) ||
      g_file_test(kFlatpakInfoPath, G_FILE_TEST_EXISTS)) {
    return TRUE;
  }
  if (!environment_has(kSnapVariable)) {
    return FALSE;
  }
  g_autofree gchar* snap_yaml_path = g_build_filename(
      g_getenv(kSnapVariable), "meta", "snap.yaml", nullptr);
  g_autofree gchar* snap_yaml = nullptr;
  if (!g_file_get_contents(snap_yaml_path, &snap_yaml, nullptr, nullptr)) {
    return TRUE;
  }
  return !daemon_snap_yaml_is_classic(snap_yaml);
}

DaemonIdentityAppMessage* daemon_app_message_from_version_json(
    const gchar* json,
    const gchar* executable_name) {
  const gchar* default_name = executable_name != nullptr ? executable_name : "";
  g_autofree gchar* name = daemon_json_string_member(json, "app_name");
  g_autofree gchar* package_name =
      daemon_json_string_member(json, "package_name");
  g_autofree gchar* version = daemon_json_string_member(json, "version");
  g_autofree gchar* build_number =
      daemon_json_string_member(json, "build_number");
  gboolean is_sandboxed = daemon_is_sandboxed();
  gboolean is_elevated = geteuid() == 0;
  return daemon_identity_app_message_new(
      non_empty_or(name, default_name),
      non_empty_or(package_name, default_name), non_empty_or(version, ""),
      non_empty_or(build_number, ""), &is_sandboxed, &is_elevated);
}

static gchar* executable_path() {
  g_autoptr(GError) error = nullptr;
  gchar* path = g_file_read_link(kExecutableLink, &error);
  if (path == nullptr) {
    g_debug("daemon: cannot resolve the executable: %s",
            error->message);
  }
  return path;
}

DaemonIdentityAppMessage* daemon_app_message_read() {
  g_autofree gchar* executable = executable_path();
  if (executable == nullptr) {
    return daemon_app_message_from_version_json(
        nullptr, non_empty_or(g_get_prgname(), ""));
  }
  g_autofree gchar* directory = g_path_get_dirname(executable);
  g_autofree gchar* name = g_path_get_basename(executable);
  g_autofree gchar* version_path = g_build_filename(
      directory, "data", "flutter_assets", "version.json", nullptr);
  g_autofree gchar* json = nullptr;
  if (!g_file_get_contents(version_path, &json, nullptr, nullptr)) {
    g_debug("daemon: no version.json at %s", version_path);
  }
  return daemon_app_message_from_version_json(json, name);
}

gchar* daemon_os_release_value(const gchar* contents, const gchar* key) {
  if (contents == nullptr) {
    return nullptr;
  }
  gsize key_length = strlen(key);
  g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
  for (gchar** line = lines; *line != nullptr; line++) {
    const gchar* text = *line;
    while (g_ascii_isspace(*text)) {
      text++;
    }
    if (strncmp(text, key, key_length) != 0 || text[key_length] != '=') {
      continue;
    }
    g_autofree gchar* raw = g_strdup(text + key_length + 1);
    g_strstrip(raw);
    gchar* value = g_shell_unquote(raw, nullptr);
    if (value == nullptr) {
      value = static_cast<gchar*>(g_steal_pointer(&raw));
    }
    if (value[0] == '\0') {
      g_free(value);
      return nullptr;
    }
    return value;
  }
  return nullptr;
}

static gchar* os_release_contents() {
  gchar* contents = nullptr;
  if (g_file_get_contents(kOsReleasePath, &contents, nullptr, nullptr)) {
    return contents;
  }
  if (g_file_get_contents(kFallbackOsReleasePath, &contents, nullptr,
                          nullptr)) {
    return contents;
  }
  return nullptr;
}

static gchar* kernel_release() {
  struct utsname system_name;
  if (uname(&system_name) != 0) {
    return g_strdup("");
  }
  return g_strdup(system_name.release);
}

DaemonIdentityHardwareMessage* daemon_hardware_message_read() {
  g_autofree gchar* manufacturer = daemon_file_text(kDmiVendorPath);
  g_autofree gchar* model = daemon_file_text(kDmiProductPath);
  if (model == nullptr) {
    model = daemon_file_text(kDeviceTreeModelPath);
  }
  g_autofree gchar* os_release = os_release_contents();
  g_autofree gchar* os_name = daemon_os_release_value(os_release, "NAME");
  g_autofree gchar* os_version =
      daemon_os_release_value(os_release, "VERSION_ID");
  g_autofree gchar* kernel = kernel_release();
  return daemon_identity_hardware_message_new(
      manufacturer, model, os_name != nullptr ? os_name : kDefaultOsName,
      os_version != nullptr ? os_version : kernel, nullptr);
}
