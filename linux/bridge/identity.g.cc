#include <cmath>

#include <string.h>
#include "identity.g.h"
static guint G_GNUC_UNUSED flpigeon_hash_double(double v) {
  if (std::isnan(v)) {
    return static_cast<guint>(0x7FF80000);
  }
  if (v == 0.0) {
    v = 0.0;
  }
  union { double d; uint64_t u; } u;
  u.d = v;
  return static_cast<guint>(u.u ^ (u.u >> 32));
}
static gboolean G_GNUC_UNUSED flpigeon_equals_double(double a, double b) {
  return (a == b) || (std::isnan(a) && std::isnan(b));
}
static gboolean G_GNUC_UNUSED flpigeon_deep_equals(FlValue* a, FlValue* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if (fl_value_get_type(a) != fl_value_get_type(b)) {
    return FALSE;
  }
  switch (fl_value_get_type(a)) {
    case FL_VALUE_TYPE_NULL:
      return TRUE;
    case FL_VALUE_TYPE_BOOL:
      return fl_value_get_bool(a) == fl_value_get_bool(b);
    case FL_VALUE_TYPE_INT:
      return fl_value_get_int(a) == fl_value_get_int(b);
    case FL_VALUE_TYPE_FLOAT: {
      return flpigeon_equals_double(fl_value_get_float(a), fl_value_get_float(b));
    }
    case FL_VALUE_TYPE_STRING:
      return g_strcmp0(fl_value_get_string(a), fl_value_get_string(b)) == 0;
    case FL_VALUE_TYPE_UINT8_LIST:
      return fl_value_get_length(a) == fl_value_get_length(b) &&
             memcmp(fl_value_get_uint8_list(a), fl_value_get_uint8_list(b), fl_value_get_length(a)) == 0;
    case FL_VALUE_TYPE_INT32_LIST:
      return fl_value_get_length(a) == fl_value_get_length(b) &&
             memcmp(fl_value_get_int32_list(a), fl_value_get_int32_list(b), fl_value_get_length(a) * sizeof(int32_t)) == 0;
    case FL_VALUE_TYPE_INT64_LIST:
      return fl_value_get_length(a) == fl_value_get_length(b) &&
             memcmp(fl_value_get_int64_list(a), fl_value_get_int64_list(b), fl_value_get_length(a) * sizeof(int64_t)) == 0;
    case FL_VALUE_TYPE_FLOAT_LIST: {
      size_t len = fl_value_get_length(a);
      if (len != fl_value_get_length(b)) {
        return FALSE;
      }
      const double* a_data = fl_value_get_float_list(a);
      const double* b_data = fl_value_get_float_list(b);
      for (size_t i = 0; i < len; i++) {
      if (!flpigeon_equals_double(a_data[i], b_data[i])) {
        return FALSE;
      }
    }
      return TRUE;
    }
    case FL_VALUE_TYPE_LIST: {
      size_t len = fl_value_get_length(a);
      if (len != fl_value_get_length(b)) {
        return FALSE;
      }
      for (size_t i = 0; i < len; i++) {
      if (!flpigeon_deep_equals(fl_value_get_list_value(a, i), fl_value_get_list_value(b, i))) {
        return FALSE;
      }
    }
      return TRUE;
    }
    case FL_VALUE_TYPE_MAP: {
      size_t len = fl_value_get_length(a);
      if (len != fl_value_get_length(b)) {
        return FALSE;
      }
      for (size_t i = 0; i < len; i++) {
      FlValue* key = fl_value_get_map_key(a, i);
      FlValue* val = fl_value_get_map_value(a, i);
      gboolean found = FALSE;
      for (size_t j = 0; j < len; j++) {
        FlValue* b_key = fl_value_get_map_key(b, j);
        if (flpigeon_deep_equals(key, b_key)) {
          FlValue* b_val = fl_value_get_map_value(b, j);
          if (flpigeon_deep_equals(val, b_val)) {
            found = TRUE;
            break;
          } else {
            return FALSE;
          }
        }
      }
      if (!found) {
        return FALSE;
      }
    }
      return TRUE;
    }
    default:
      return FALSE;
  }
  return FALSE;
}
static guint G_GNUC_UNUSED flpigeon_deep_hash(FlValue* value) {
  if (value == nullptr) {
    return 0;
  }
  switch (fl_value_get_type(value)) {
    case FL_VALUE_TYPE_NULL:
      return 0;
    case FL_VALUE_TYPE_BOOL:
      return fl_value_get_bool(value) ? 1231 : 1237;
    case FL_VALUE_TYPE_INT: {
      int64_t v = fl_value_get_int(value);
      return static_cast<guint>(v ^ (v >> 32));
    }
    case FL_VALUE_TYPE_FLOAT:
      return flpigeon_hash_double(fl_value_get_float(value));
    case FL_VALUE_TYPE_STRING:
      return g_str_hash(fl_value_get_string(value));
    case FL_VALUE_TYPE_UINT8_LIST: {
      guint result = 1;
      size_t len = fl_value_get_length(value);
      const uint8_t* data = fl_value_get_uint8_list(value);
      for (size_t i = 0; i < len; i++) {
        result = result * 31 + data[i];
      }
      return result;
    }
    case FL_VALUE_TYPE_INT32_LIST: {
      guint result = 1;
      size_t len = fl_value_get_length(value);
      const int32_t* data = fl_value_get_int32_list(value);
      for (size_t i = 0; i < len; i++) {
        result = result * 31 + static_cast<guint>(data[i]);
      }
      return result;
    }
    case FL_VALUE_TYPE_INT64_LIST: {
      guint result = 1;
      size_t len = fl_value_get_length(value);
      const int64_t* data = fl_value_get_int64_list(value);
      for (size_t i = 0; i < len; i++) {
        result = result * 31 + static_cast<guint>(data[i] ^ (data[i] >> 32));
      }
      return result;
    }
    case FL_VALUE_TYPE_FLOAT_LIST: {
      guint result = 1;
      size_t len = fl_value_get_length(value);
      const double* data = fl_value_get_float_list(value);
      for (size_t i = 0; i < len; i++) {
      result = result * 31 + flpigeon_hash_double(data[i]);
    }
      return result;
    }
    case FL_VALUE_TYPE_LIST: {
      guint result = 1;
      size_t len = fl_value_get_length(value);
      for (size_t i = 0; i < len; i++) {
      result = result * 31 + flpigeon_deep_hash(fl_value_get_list_value(value, i));
    }
      return result;
    }
    case FL_VALUE_TYPE_MAP: {
      guint result = 0;
      size_t len = fl_value_get_length(value);
      for (size_t i = 0; i < len; i++) {
      result += ((flpigeon_deep_hash(fl_value_get_map_key(value, i)) * 31) ^ flpigeon_deep_hash(fl_value_get_map_value(value, i)));
    }
      return result;
    }
    default:
      return static_cast<guint>(fl_value_get_type(value));
  }
  return 0;
}
static gchar* G_GNUC_UNUSED flpigeon_to_string(FlValue* value) {
  if (value == nullptr) {
    return g_strdup("null");
  }
  switch (fl_value_get_type(value)) {
    case FL_VALUE_TYPE_NULL:
      return g_strdup("null");
    case FL_VALUE_TYPE_BOOL:
      return g_strdup(fl_value_get_bool(value) ? "true" : "false");
    case FL_VALUE_TYPE_INT:
      return g_strdup_printf("%" G_GINT64_FORMAT, fl_value_get_int(value));
    case FL_VALUE_TYPE_FLOAT:
      return g_strdup_printf("%g", fl_value_get_float(value));
    case FL_VALUE_TYPE_STRING:
      return g_strdup_printf("\"%s\"", fl_value_get_string(value));
    case FL_VALUE_TYPE_UINT8_LIST: {
      GString* str = g_string_new("[");
      size_t len = fl_value_get_length(value);
      const uint8_t* data = fl_value_get_uint8_list(value);
      for (size_t i = 0; i < len; i++) {
        if (i > 0) {
          g_string_append(str, ", ");
        }
        g_string_append_printf(str, "%d", data[i]);
      }
      g_string_append(str, "]");
      return g_string_free(str, FALSE);
    }
    case FL_VALUE_TYPE_INT32_LIST: {
      GString* str = g_string_new("[");
      size_t len = fl_value_get_length(value);
      const int32_t* data = fl_value_get_int32_list(value);
      for (size_t i = 0; i < len; i++) {
        if (i > 0) {
          g_string_append(str, ", ");
        }
        g_string_append_printf(str, "%d", data[i]);
      }
      g_string_append(str, "]");
      return g_string_free(str, FALSE);
    }
    case FL_VALUE_TYPE_INT64_LIST: {
      GString* str = g_string_new("[");
      size_t len = fl_value_get_length(value);
      const int64_t* data = fl_value_get_int64_list(value);
      for (size_t i = 0; i < len; i++) {
        if (i > 0) {
          g_string_append(str, ", ");
        }
        g_string_append_printf(str, "%" G_GINT64_FORMAT, data[i]);
      }
      g_string_append(str, "]");
      return g_string_free(str, FALSE);
    }
    case FL_VALUE_TYPE_FLOAT_LIST: {
      GString* str = g_string_new("[");
      size_t len = fl_value_get_length(value);
      const double* data = fl_value_get_float_list(value);
      for (size_t i = 0; i < len; i++) {
        if (i > 0) {
          g_string_append(str, ", ");
        }
        g_string_append_printf(str, "%g", data[i]);
      }
      g_string_append(str, "]");
      return g_string_free(str, FALSE);
    }
    case FL_VALUE_TYPE_LIST: {
      GString* str = g_string_new("[");
      size_t len = fl_value_get_length(value);
      for (size_t i = 0; i < len; i++) {
        if (i > 0) {
          g_string_append(str, ", ");
        }
        gchar* item_str = flpigeon_to_string(fl_value_get_list_value(value, i));
        g_string_append(str, item_str);
        g_free(item_str);
      }
      g_string_append(str, "]");
      return g_string_free(str, FALSE);
    }
    case FL_VALUE_TYPE_MAP: {
      GString* str = g_string_new("{");
      size_t len = fl_value_get_length(value);
      for (size_t i = 0; i < len; i++) {
        if (i > 0) {
          g_string_append(str, ", ");
        }
        gchar* key_str = flpigeon_to_string(fl_value_get_map_key(value, i));
        gchar* val_str = flpigeon_to_string(fl_value_get_map_value(value, i));
        g_string_append_printf(str, "%s: %s", key_str, val_str);
        g_free(key_str);
        g_free(val_str);
      }
      g_string_append(str, "}");
      return g_string_free(str, FALSE);
    }
    default:
      return g_strdup("[custom]");
  }
  return g_strdup("null");
}

struct _DaemonIdentityAppMessage {
  GObject parent_instance;

  gchar* name;
  gchar* package_name;
  gchar* version;
  gchar* build_number;
  gboolean* is_sandboxed;
  gboolean* is_elevated;
};

G_DEFINE_TYPE(DaemonIdentityAppMessage, daemon_identity_app_message, G_TYPE_OBJECT)

static void daemon_identity_app_message_dispose(GObject* object) {
  DaemonIdentityAppMessage* self = DAEMON_IDENTITY_APP_MESSAGE(object);
  g_clear_pointer(&self->name, g_free);
  g_clear_pointer(&self->package_name, g_free);
  g_clear_pointer(&self->version, g_free);
  g_clear_pointer(&self->build_number, g_free);
  g_clear_pointer(&self->is_sandboxed, g_free);
  g_clear_pointer(&self->is_elevated, g_free);
  G_OBJECT_CLASS(daemon_identity_app_message_parent_class)->dispose(object);
}

static void daemon_identity_app_message_init(DaemonIdentityAppMessage* self) {
}

static void daemon_identity_app_message_class_init(DaemonIdentityAppMessageClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_identity_app_message_dispose;
}

DaemonIdentityAppMessage* daemon_identity_app_message_new(const gchar* name, const gchar* package_name, const gchar* version, const gchar* build_number, gboolean* is_sandboxed, gboolean* is_elevated) {
  DaemonIdentityAppMessage* self = DAEMON_IDENTITY_APP_MESSAGE(g_object_new(daemon_identity_app_message_get_type(), nullptr));
  self->name = g_strdup(name);
  self->package_name = g_strdup(package_name);
  self->version = g_strdup(version);
  self->build_number = g_strdup(build_number);
  if (is_sandboxed != nullptr) {
    self->is_sandboxed = static_cast<gboolean*>(malloc(sizeof(gboolean)));
    *self->is_sandboxed = *is_sandboxed;
  }
  else {
    self->is_sandboxed = nullptr;
  }
  if (is_elevated != nullptr) {
    self->is_elevated = static_cast<gboolean*>(malloc(sizeof(gboolean)));
    *self->is_elevated = *is_elevated;
  }
  else {
    self->is_elevated = nullptr;
  }
  return self;
}

const gchar* daemon_identity_app_message_get_name(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), nullptr);
  return self->name;
}

const gchar* daemon_identity_app_message_get_package_name(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), nullptr);
  return self->package_name;
}

const gchar* daemon_identity_app_message_get_version(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), nullptr);
  return self->version;
}

const gchar* daemon_identity_app_message_get_build_number(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), nullptr);
  return self->build_number;
}

gboolean* daemon_identity_app_message_get_is_sandboxed(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), nullptr);
  return self->is_sandboxed;
}

gboolean* daemon_identity_app_message_get_is_elevated(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), nullptr);
  return self->is_elevated;
}

static FlValue* daemon_identity_app_message_to_list(DaemonIdentityAppMessage* self) {
  FlValue* values = fl_value_new_list();
  fl_value_append_take(values, fl_value_new_string(self->name));
  fl_value_append_take(values, fl_value_new_string(self->package_name));
  fl_value_append_take(values, fl_value_new_string(self->version));
  fl_value_append_take(values, fl_value_new_string(self->build_number));
  fl_value_append_take(values, self->is_sandboxed != nullptr ? fl_value_new_bool(*self->is_sandboxed) : fl_value_new_null());
  fl_value_append_take(values, self->is_elevated != nullptr ? fl_value_new_bool(*self->is_elevated) : fl_value_new_null());
  return values;
}

static DaemonIdentityAppMessage* daemon_identity_app_message_new_from_list(FlValue* values) {
  FlValue* value0 = fl_value_get_list_value(values, 0);
  const gchar* name = fl_value_get_string(value0);
  FlValue* value1 = fl_value_get_list_value(values, 1);
  const gchar* package_name = fl_value_get_string(value1);
  FlValue* value2 = fl_value_get_list_value(values, 2);
  const gchar* version = fl_value_get_string(value2);
  FlValue* value3 = fl_value_get_list_value(values, 3);
  const gchar* build_number = fl_value_get_string(value3);
  FlValue* value4 = fl_value_get_list_value(values, 4);
  gboolean* is_sandboxed = nullptr;
  gboolean is_sandboxed_value;
  if (fl_value_get_type(value4) != FL_VALUE_TYPE_NULL) {
    is_sandboxed_value = fl_value_get_bool(value4);
    is_sandboxed = &is_sandboxed_value;
  }
  FlValue* value5 = fl_value_get_list_value(values, 5);
  gboolean* is_elevated = nullptr;
  gboolean is_elevated_value;
  if (fl_value_get_type(value5) != FL_VALUE_TYPE_NULL) {
    is_elevated_value = fl_value_get_bool(value5);
    is_elevated = &is_elevated_value;
  }
  return daemon_identity_app_message_new(name, package_name, version, build_number, is_sandboxed, is_elevated);
}

gboolean daemon_identity_app_message_equals(DaemonIdentityAppMessage* a, DaemonIdentityAppMessage* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if (g_strcmp0(a->name, b->name) != 0) {
    return FALSE;
  }
  if (g_strcmp0(a->package_name, b->package_name) != 0) {
    return FALSE;
  }
  if (g_strcmp0(a->version, b->version) != 0) {
    return FALSE;
  }
  if (g_strcmp0(a->build_number, b->build_number) != 0) {
    return FALSE;
  }
  if ((a->is_sandboxed == nullptr) != (b->is_sandboxed == nullptr)) {
    return FALSE;
  }
  if (a->is_sandboxed != nullptr && *a->is_sandboxed != *b->is_sandboxed) {
    return FALSE;
  }
  if ((a->is_elevated == nullptr) != (b->is_elevated == nullptr)) {
    return FALSE;
  }
  if (a->is_elevated != nullptr && *a->is_elevated != *b->is_elevated) {
    return FALSE;
  }
  return TRUE;
}

guint daemon_identity_app_message_hash(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), 0);
  guint result = 0;
  result = result * 31 + (self->name != nullptr ? g_str_hash(self->name) : 0);
  result = result * 31 + (self->package_name != nullptr ? g_str_hash(self->package_name) : 0);
  result = result * 31 + (self->version != nullptr ? g_str_hash(self->version) : 0);
  result = result * 31 + (self->build_number != nullptr ? g_str_hash(self->build_number) : 0);
  result = result * 31 + (self->is_sandboxed != nullptr ? static_cast<guint>(*self->is_sandboxed) : 0);
  result = result * 31 + (self->is_elevated != nullptr ? static_cast<guint>(*self->is_elevated) : 0);
  return result;
}

gchar* daemon_identity_app_message_to_string(DaemonIdentityAppMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_APP_MESSAGE(self), NULL);
  GString* str = g_string_new("AppMessage(");
  g_string_append(str, "name: ");
  if (self->name != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->name);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", package_name: ");
  if (self->package_name != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->package_name);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", version: ");
  if (self->version != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->version);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", build_number: ");
  if (self->build_number != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->build_number);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", is_sandboxed: ");
  if (self->is_sandboxed != nullptr) {
    g_string_append(str, *self->is_sandboxed ? "true" : "false");
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", is_elevated: ");
  if (self->is_elevated != nullptr) {
    g_string_append(str, *self->is_elevated ? "true" : "false");
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ")");
  return g_string_free(str, FALSE);
}

struct _DaemonIdentityHardwareMessage {
  GObject parent_instance;

  gchar* manufacturer;
  gchar* model;
  gchar* os_name;
  gchar* os_version;
  gboolean* has_haptics;
};

G_DEFINE_TYPE(DaemonIdentityHardwareMessage, daemon_identity_hardware_message, G_TYPE_OBJECT)

static void daemon_identity_hardware_message_dispose(GObject* object) {
  DaemonIdentityHardwareMessage* self = DAEMON_IDENTITY_HARDWARE_MESSAGE(object);
  g_clear_pointer(&self->manufacturer, g_free);
  g_clear_pointer(&self->model, g_free);
  g_clear_pointer(&self->os_name, g_free);
  g_clear_pointer(&self->os_version, g_free);
  g_clear_pointer(&self->has_haptics, g_free);
  G_OBJECT_CLASS(daemon_identity_hardware_message_parent_class)->dispose(object);
}

static void daemon_identity_hardware_message_init(DaemonIdentityHardwareMessage* self) {
}

static void daemon_identity_hardware_message_class_init(DaemonIdentityHardwareMessageClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_identity_hardware_message_dispose;
}

DaemonIdentityHardwareMessage* daemon_identity_hardware_message_new(const gchar* manufacturer, const gchar* model, const gchar* os_name, const gchar* os_version, gboolean* has_haptics) {
  DaemonIdentityHardwareMessage* self = DAEMON_IDENTITY_HARDWARE_MESSAGE(g_object_new(daemon_identity_hardware_message_get_type(), nullptr));
  if (manufacturer != nullptr) {
    self->manufacturer = g_strdup(manufacturer);
  }
  else {
    self->manufacturer = nullptr;
  }
  if (model != nullptr) {
    self->model = g_strdup(model);
  }
  else {
    self->model = nullptr;
  }
  self->os_name = g_strdup(os_name);
  self->os_version = g_strdup(os_version);
  if (has_haptics != nullptr) {
    self->has_haptics = static_cast<gboolean*>(malloc(sizeof(gboolean)));
    *self->has_haptics = *has_haptics;
  }
  else {
    self->has_haptics = nullptr;
  }
  return self;
}

const gchar* daemon_identity_hardware_message_get_manufacturer(DaemonIdentityHardwareMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_HARDWARE_MESSAGE(self), nullptr);
  return self->manufacturer;
}

const gchar* daemon_identity_hardware_message_get_model(DaemonIdentityHardwareMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_HARDWARE_MESSAGE(self), nullptr);
  return self->model;
}

const gchar* daemon_identity_hardware_message_get_os_name(DaemonIdentityHardwareMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_HARDWARE_MESSAGE(self), nullptr);
  return self->os_name;
}

const gchar* daemon_identity_hardware_message_get_os_version(DaemonIdentityHardwareMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_HARDWARE_MESSAGE(self), nullptr);
  return self->os_version;
}

gboolean* daemon_identity_hardware_message_get_has_haptics(DaemonIdentityHardwareMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_HARDWARE_MESSAGE(self), nullptr);
  return self->has_haptics;
}

static FlValue* daemon_identity_hardware_message_to_list(DaemonIdentityHardwareMessage* self) {
  FlValue* values = fl_value_new_list();
  fl_value_append_take(values, self->manufacturer != nullptr ? fl_value_new_string(self->manufacturer) : fl_value_new_null());
  fl_value_append_take(values, self->model != nullptr ? fl_value_new_string(self->model) : fl_value_new_null());
  fl_value_append_take(values, fl_value_new_string(self->os_name));
  fl_value_append_take(values, fl_value_new_string(self->os_version));
  fl_value_append_take(values, self->has_haptics != nullptr ? fl_value_new_bool(*self->has_haptics) : fl_value_new_null());
  return values;
}

static DaemonIdentityHardwareMessage* daemon_identity_hardware_message_new_from_list(FlValue* values) {
  FlValue* value0 = fl_value_get_list_value(values, 0);
  const gchar* manufacturer = nullptr;
  if (fl_value_get_type(value0) != FL_VALUE_TYPE_NULL) {
    manufacturer = fl_value_get_string(value0);
  }
  FlValue* value1 = fl_value_get_list_value(values, 1);
  const gchar* model = nullptr;
  if (fl_value_get_type(value1) != FL_VALUE_TYPE_NULL) {
    model = fl_value_get_string(value1);
  }
  FlValue* value2 = fl_value_get_list_value(values, 2);
  const gchar* os_name = fl_value_get_string(value2);
  FlValue* value3 = fl_value_get_list_value(values, 3);
  const gchar* os_version = fl_value_get_string(value3);
  FlValue* value4 = fl_value_get_list_value(values, 4);
  gboolean* has_haptics = nullptr;
  gboolean has_haptics_value;
  if (fl_value_get_type(value4) != FL_VALUE_TYPE_NULL) {
    has_haptics_value = fl_value_get_bool(value4);
    has_haptics = &has_haptics_value;
  }
  return daemon_identity_hardware_message_new(manufacturer, model, os_name, os_version, has_haptics);
}

gboolean daemon_identity_hardware_message_equals(DaemonIdentityHardwareMessage* a, DaemonIdentityHardwareMessage* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if (g_strcmp0(a->manufacturer, b->manufacturer) != 0) {
    return FALSE;
  }
  if (g_strcmp0(a->model, b->model) != 0) {
    return FALSE;
  }
  if (g_strcmp0(a->os_name, b->os_name) != 0) {
    return FALSE;
  }
  if (g_strcmp0(a->os_version, b->os_version) != 0) {
    return FALSE;
  }
  if ((a->has_haptics == nullptr) != (b->has_haptics == nullptr)) {
    return FALSE;
  }
  if (a->has_haptics != nullptr && *a->has_haptics != *b->has_haptics) {
    return FALSE;
  }
  return TRUE;
}

guint daemon_identity_hardware_message_hash(DaemonIdentityHardwareMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_HARDWARE_MESSAGE(self), 0);
  guint result = 0;
  result = result * 31 + (self->manufacturer != nullptr ? g_str_hash(self->manufacturer) : 0);
  result = result * 31 + (self->model != nullptr ? g_str_hash(self->model) : 0);
  result = result * 31 + (self->os_name != nullptr ? g_str_hash(self->os_name) : 0);
  result = result * 31 + (self->os_version != nullptr ? g_str_hash(self->os_version) : 0);
  result = result * 31 + (self->has_haptics != nullptr ? static_cast<guint>(*self->has_haptics) : 0);
  return result;
}

gchar* daemon_identity_hardware_message_to_string(DaemonIdentityHardwareMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_HARDWARE_MESSAGE(self), NULL);
  GString* str = g_string_new("HardwareMessage(");
  g_string_append(str, "manufacturer: ");
  if (self->manufacturer != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->manufacturer);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", model: ");
  if (self->model != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->model);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", os_name: ");
  if (self->os_name != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->os_name);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", os_version: ");
  if (self->os_version != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->os_version);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", has_haptics: ");
  if (self->has_haptics != nullptr) {
    g_string_append(str, *self->has_haptics ? "true" : "false");
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ")");
  return g_string_free(str, FALSE);
}

struct _DaemonIdentityIdentityMessage {
  GObject parent_instance;

  DaemonIdentityAppMessage* app;
  DaemonIdentityHardwareMessage* hardware;
};

G_DEFINE_TYPE(DaemonIdentityIdentityMessage, daemon_identity_identity_message, G_TYPE_OBJECT)

static void daemon_identity_identity_message_dispose(GObject* object) {
  DaemonIdentityIdentityMessage* self = DAEMON_IDENTITY_IDENTITY_MESSAGE(object);
  g_clear_object(&self->app);
  g_clear_object(&self->hardware);
  G_OBJECT_CLASS(daemon_identity_identity_message_parent_class)->dispose(object);
}

static void daemon_identity_identity_message_init(DaemonIdentityIdentityMessage* self) {
}

static void daemon_identity_identity_message_class_init(DaemonIdentityIdentityMessageClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_identity_identity_message_dispose;
}

DaemonIdentityIdentityMessage* daemon_identity_identity_message_new(DaemonIdentityAppMessage* app, DaemonIdentityHardwareMessage* hardware) {
  DaemonIdentityIdentityMessage* self = DAEMON_IDENTITY_IDENTITY_MESSAGE(g_object_new(daemon_identity_identity_message_get_type(), nullptr));
  self->app = DAEMON_IDENTITY_APP_MESSAGE(g_object_ref(app));
  self->hardware = DAEMON_IDENTITY_HARDWARE_MESSAGE(g_object_ref(hardware));
  return self;
}

DaemonIdentityAppMessage* daemon_identity_identity_message_get_app(DaemonIdentityIdentityMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_IDENTITY_MESSAGE(self), nullptr);
  return self->app;
}

DaemonIdentityHardwareMessage* daemon_identity_identity_message_get_hardware(DaemonIdentityIdentityMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_IDENTITY_MESSAGE(self), nullptr);
  return self->hardware;
}

static FlValue* daemon_identity_identity_message_to_list(DaemonIdentityIdentityMessage* self) {
  FlValue* values = fl_value_new_list();
  fl_value_append_take(values, fl_value_new_custom_object(daemon_identity_app_message_type_id, G_OBJECT(self->app)));
  fl_value_append_take(values, fl_value_new_custom_object(daemon_identity_hardware_message_type_id, G_OBJECT(self->hardware)));
  return values;
}

static DaemonIdentityIdentityMessage* daemon_identity_identity_message_new_from_list(FlValue* values) {
  FlValue* value0 = fl_value_get_list_value(values, 0);
  DaemonIdentityAppMessage* app = DAEMON_IDENTITY_APP_MESSAGE(fl_value_get_custom_value_object(value0));
  FlValue* value1 = fl_value_get_list_value(values, 1);
  DaemonIdentityHardwareMessage* hardware = DAEMON_IDENTITY_HARDWARE_MESSAGE(fl_value_get_custom_value_object(value1));
  return daemon_identity_identity_message_new(app, hardware);
}

gboolean daemon_identity_identity_message_equals(DaemonIdentityIdentityMessage* a, DaemonIdentityIdentityMessage* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if (!daemon_identity_app_message_equals(a->app, b->app)) {
    return FALSE;
  }
  if (!daemon_identity_hardware_message_equals(a->hardware, b->hardware)) {
    return FALSE;
  }
  return TRUE;
}

guint daemon_identity_identity_message_hash(DaemonIdentityIdentityMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_IDENTITY_MESSAGE(self), 0);
  guint result = 0;
  result = result * 31 + daemon_identity_app_message_hash(self->app);
  result = result * 31 + daemon_identity_hardware_message_hash(self->hardware);
  return result;
}

gchar* daemon_identity_identity_message_to_string(DaemonIdentityIdentityMessage* self) {
  g_return_val_if_fail(DAEMON_IDENTITY_IS_IDENTITY_MESSAGE(self), NULL);
  GString* str = g_string_new("IdentityMessage(");
  g_string_append(str, "app: ");
  if (self->app != nullptr) {
    gchar* field_str = daemon_identity_app_message_to_string(self->app);
    g_string_append(str, field_str);
    g_free(field_str);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", hardware: ");
  if (self->hardware != nullptr) {
    gchar* field_str = daemon_identity_hardware_message_to_string(self->hardware);
    g_string_append(str, field_str);
    g_free(field_str);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ")");
  return g_string_free(str, FALSE);
}

struct _DaemonIdentityMessageCodec {
  FlStandardMessageCodec parent_instance;
};

G_DEFINE_TYPE(DaemonIdentityMessageCodec, daemon_identity_message_codec, fl_standard_message_codec_get_type())

const int daemon_identity_app_message_type_id = 129;
const int daemon_identity_hardware_message_type_id = 130;
const int daemon_identity_identity_message_type_id = 131;

static gboolean daemon_identity_message_codec_write_daemon_identity_app_message(FlStandardMessageCodec* codec, GByteArray* buffer, DaemonIdentityAppMessage* value, GError** error) {
  uint8_t type = daemon_identity_app_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  g_autoptr(FlValue) values = daemon_identity_app_message_to_list(value);
  return fl_standard_message_codec_write_value(codec, buffer, values, error);
}

static gboolean daemon_identity_message_codec_write_daemon_identity_hardware_message(FlStandardMessageCodec* codec, GByteArray* buffer, DaemonIdentityHardwareMessage* value, GError** error) {
  uint8_t type = daemon_identity_hardware_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  g_autoptr(FlValue) values = daemon_identity_hardware_message_to_list(value);
  return fl_standard_message_codec_write_value(codec, buffer, values, error);
}

static gboolean daemon_identity_message_codec_write_daemon_identity_identity_message(FlStandardMessageCodec* codec, GByteArray* buffer, DaemonIdentityIdentityMessage* value, GError** error) {
  uint8_t type = daemon_identity_identity_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  g_autoptr(FlValue) values = daemon_identity_identity_message_to_list(value);
  return fl_standard_message_codec_write_value(codec, buffer, values, error);
}

static gboolean daemon_identity_message_codec_write_value(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  if (fl_value_get_type(value) == FL_VALUE_TYPE_CUSTOM) {
    switch (fl_value_get_custom_type(value)) {
      case daemon_identity_app_message_type_id:
        return daemon_identity_message_codec_write_daemon_identity_app_message(codec, buffer, DAEMON_IDENTITY_APP_MESSAGE(fl_value_get_custom_value_object(value)), error);
      case daemon_identity_hardware_message_type_id:
        return daemon_identity_message_codec_write_daemon_identity_hardware_message(codec, buffer, DAEMON_IDENTITY_HARDWARE_MESSAGE(fl_value_get_custom_value_object(value)), error);
      case daemon_identity_identity_message_type_id:
        return daemon_identity_message_codec_write_daemon_identity_identity_message(codec, buffer, DAEMON_IDENTITY_IDENTITY_MESSAGE(fl_value_get_custom_value_object(value)), error);
    }
  }

  return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_identity_message_codec_parent_class)->write_value(codec, buffer, value, error);
}

static FlValue* daemon_identity_message_codec_read_daemon_identity_app_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  g_autoptr(FlValue) values = fl_standard_message_codec_read_value(codec, buffer, offset, error);
  if (values == nullptr) {
    return nullptr;
  }

  g_autoptr(DaemonIdentityAppMessage) value = daemon_identity_app_message_new_from_list(values);
  if (value == nullptr) {
    g_set_error(error, FL_MESSAGE_CODEC_ERROR, FL_MESSAGE_CODEC_ERROR_FAILED, "Invalid data received for MessageData");
    return nullptr;
  }

  return fl_value_new_custom_object(daemon_identity_app_message_type_id, G_OBJECT(value));
}

static FlValue* daemon_identity_message_codec_read_daemon_identity_hardware_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  g_autoptr(FlValue) values = fl_standard_message_codec_read_value(codec, buffer, offset, error);
  if (values == nullptr) {
    return nullptr;
  }

  g_autoptr(DaemonIdentityHardwareMessage) value = daemon_identity_hardware_message_new_from_list(values);
  if (value == nullptr) {
    g_set_error(error, FL_MESSAGE_CODEC_ERROR, FL_MESSAGE_CODEC_ERROR_FAILED, "Invalid data received for MessageData");
    return nullptr;
  }

  return fl_value_new_custom_object(daemon_identity_hardware_message_type_id, G_OBJECT(value));
}

static FlValue* daemon_identity_message_codec_read_daemon_identity_identity_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  g_autoptr(FlValue) values = fl_standard_message_codec_read_value(codec, buffer, offset, error);
  if (values == nullptr) {
    return nullptr;
  }

  g_autoptr(DaemonIdentityIdentityMessage) value = daemon_identity_identity_message_new_from_list(values);
  if (value == nullptr) {
    g_set_error(error, FL_MESSAGE_CODEC_ERROR, FL_MESSAGE_CODEC_ERROR_FAILED, "Invalid data received for MessageData");
    return nullptr;
  }

  return fl_value_new_custom_object(daemon_identity_identity_message_type_id, G_OBJECT(value));
}

static FlValue* daemon_identity_message_codec_read_value_of_type(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, int type, GError** error) {
  switch (type) {
    case daemon_identity_app_message_type_id:
      return daemon_identity_message_codec_read_daemon_identity_app_message(codec, buffer, offset, error);
    case daemon_identity_hardware_message_type_id:
      return daemon_identity_message_codec_read_daemon_identity_hardware_message(codec, buffer, offset, error);
    case daemon_identity_identity_message_type_id:
      return daemon_identity_message_codec_read_daemon_identity_identity_message(codec, buffer, offset, error);
    default:
      return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_identity_message_codec_parent_class)->read_value_of_type(codec, buffer, offset, type, error);
  }
}

static void daemon_identity_message_codec_init(DaemonIdentityMessageCodec* self) {
}

static void daemon_identity_message_codec_class_init(DaemonIdentityMessageCodecClass* klass) {
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->write_value = daemon_identity_message_codec_write_value;
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->read_value_of_type = daemon_identity_message_codec_read_value_of_type;
}

static DaemonIdentityMessageCodec* daemon_identity_message_codec_new() {
  DaemonIdentityMessageCodec* self = DAEMON_IDENTITY_MESSAGE_CODEC(g_object_new(daemon_identity_message_codec_get_type(), nullptr));
  return self;
}

struct _DaemonIdentityIdentityHostApiReadResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonIdentityIdentityHostApiReadResponse, daemon_identity_identity_host_api_read_response, G_TYPE_OBJECT)

static void daemon_identity_identity_host_api_read_response_dispose(GObject* object) {
  DaemonIdentityIdentityHostApiReadResponse* self = DAEMON_IDENTITY_IDENTITY_HOST_API_READ_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_identity_identity_host_api_read_response_parent_class)->dispose(object);
}

static void daemon_identity_identity_host_api_read_response_init(DaemonIdentityIdentityHostApiReadResponse* self) {
}

static void daemon_identity_identity_host_api_read_response_class_init(DaemonIdentityIdentityHostApiReadResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_identity_identity_host_api_read_response_dispose;
}

DaemonIdentityIdentityHostApiReadResponse* daemon_identity_identity_host_api_read_response_new(DaemonIdentityIdentityMessage* return_value) {
  DaemonIdentityIdentityHostApiReadResponse* self = DAEMON_IDENTITY_IDENTITY_HOST_API_READ_RESPONSE(g_object_new(daemon_identity_identity_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_custom_object(daemon_identity_identity_message_type_id, G_OBJECT(return_value)));
  return self;
}

DaemonIdentityIdentityHostApiReadResponse* daemon_identity_identity_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonIdentityIdentityHostApiReadResponse* self = DAEMON_IDENTITY_IDENTITY_HOST_API_READ_RESPONSE(g_object_new(daemon_identity_identity_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonIdentityIdentityHostApi {
  GObject parent_instance;

  const DaemonIdentityIdentityHostApiVTable* vtable;
  gpointer user_data;
  GDestroyNotify user_data_free_func;
};

G_DEFINE_TYPE(DaemonIdentityIdentityHostApi, daemon_identity_identity_host_api, G_TYPE_OBJECT)

static void daemon_identity_identity_host_api_dispose(GObject* object) {
  DaemonIdentityIdentityHostApi* self = DAEMON_IDENTITY_IDENTITY_HOST_API(object);
  if (self->user_data != nullptr) {
    self->user_data_free_func(self->user_data);
  }
  self->user_data = nullptr;
  G_OBJECT_CLASS(daemon_identity_identity_host_api_parent_class)->dispose(object);
}

static void daemon_identity_identity_host_api_init(DaemonIdentityIdentityHostApi* self) {
}

static void daemon_identity_identity_host_api_class_init(DaemonIdentityIdentityHostApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_identity_identity_host_api_dispose;
}

static DaemonIdentityIdentityHostApi* daemon_identity_identity_host_api_new(const DaemonIdentityIdentityHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  DaemonIdentityIdentityHostApi* self = DAEMON_IDENTITY_IDENTITY_HOST_API(g_object_new(daemon_identity_identity_host_api_get_type(), nullptr));
  self->vtable = vtable;
  self->user_data = user_data;
  self->user_data_free_func = user_data_free_func;
  return self;
}

static void daemon_identity_identity_host_api_read_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonIdentityIdentityHostApi* self = DAEMON_IDENTITY_IDENTITY_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->read == nullptr) {
    return;
  }

  g_autoptr(DaemonIdentityIdentityHostApiReadResponse) response = self->vtable->read(self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "IdentityHostApi", "read");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "IdentityHostApi", "read", error->message);
  }
}

void daemon_identity_identity_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonIdentityIdentityHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  g_autoptr(DaemonIdentityIdentityHostApi) api_data = daemon_identity_identity_host_api_new(vtable, user_data, user_data_free_func);

  g_autoptr(DaemonIdentityMessageCodec) codec = daemon_identity_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.IdentityHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, daemon_identity_identity_host_api_read_cb, g_object_ref(api_data), g_object_unref);
}

void daemon_identity_identity_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");

  g_autoptr(DaemonIdentityMessageCodec) codec = daemon_identity_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.IdentityHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, nullptr, nullptr, nullptr);
}
