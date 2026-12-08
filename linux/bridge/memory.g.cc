#include <cmath>

#include <string.h>
#include "memory.g.h"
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

struct _DaemonMemoryMemoryMessage {
  GObject parent_instance;

  int64_t total_bytes;
  int64_t* available_bytes;
  DaemonMemoryMemoryPressureMessage* pressure;
};

G_DEFINE_TYPE(DaemonMemoryMemoryMessage, daemon_memory_memory_message, G_TYPE_OBJECT)

static void daemon_memory_memory_message_dispose(GObject* object) {
  DaemonMemoryMemoryMessage* self = DAEMON_MEMORY_MEMORY_MESSAGE(object);
  g_clear_pointer(&self->available_bytes, g_free);
  g_clear_pointer(&self->pressure, g_free);
  G_OBJECT_CLASS(daemon_memory_memory_message_parent_class)->dispose(object);
}

static void daemon_memory_memory_message_init(DaemonMemoryMemoryMessage* self) {
}

static void daemon_memory_memory_message_class_init(DaemonMemoryMemoryMessageClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_memory_memory_message_dispose;
}

DaemonMemoryMemoryMessage* daemon_memory_memory_message_new(int64_t total_bytes, int64_t* available_bytes, DaemonMemoryMemoryPressureMessage* pressure) {
  DaemonMemoryMemoryMessage* self = DAEMON_MEMORY_MEMORY_MESSAGE(g_object_new(daemon_memory_memory_message_get_type(), nullptr));
  self->total_bytes = total_bytes;
  if (available_bytes != nullptr) {
    self->available_bytes = static_cast<int64_t*>(malloc(sizeof(int64_t)));
    *self->available_bytes = *available_bytes;
  }
  else {
    self->available_bytes = nullptr;
  }
  if (pressure != nullptr) {
    self->pressure = static_cast<DaemonMemoryMemoryPressureMessage*>(malloc(sizeof(DaemonMemoryMemoryPressureMessage)));
    *self->pressure = *pressure;
  }
  else {
    self->pressure = nullptr;
  }
  return self;
}

int64_t daemon_memory_memory_message_get_total_bytes(DaemonMemoryMemoryMessage* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_MESSAGE(self), 0);
  return self->total_bytes;
}

int64_t* daemon_memory_memory_message_get_available_bytes(DaemonMemoryMemoryMessage* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_MESSAGE(self), nullptr);
  return self->available_bytes;
}

DaemonMemoryMemoryPressureMessage* daemon_memory_memory_message_get_pressure(DaemonMemoryMemoryMessage* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_MESSAGE(self), nullptr);
  return self->pressure;
}

static FlValue* daemon_memory_memory_message_to_list(DaemonMemoryMemoryMessage* self) {
  FlValue* values = fl_value_new_list();
  fl_value_append_take(values, fl_value_new_int(self->total_bytes));
  fl_value_append_take(values, self->available_bytes != nullptr ? fl_value_new_int(*self->available_bytes) : fl_value_new_null());
  fl_value_append_take(values, self->pressure != nullptr ? fl_value_new_custom(daemon_memory_memory_pressure_message_type_id, fl_value_new_int(*self->pressure), (GDestroyNotify)fl_value_unref) : fl_value_new_null());
  return values;
}

static DaemonMemoryMemoryMessage* daemon_memory_memory_message_new_from_list(FlValue* values) {
  FlValue* value0 = fl_value_get_list_value(values, 0);
  int64_t total_bytes = fl_value_get_int(value0);
  FlValue* value1 = fl_value_get_list_value(values, 1);
  int64_t* available_bytes = nullptr;
  int64_t available_bytes_value;
  if (fl_value_get_type(value1) != FL_VALUE_TYPE_NULL) {
    available_bytes_value = fl_value_get_int(value1);
    available_bytes = &available_bytes_value;
  }
  FlValue* value2 = fl_value_get_list_value(values, 2);
  DaemonMemoryMemoryPressureMessage* pressure = nullptr;
  DaemonMemoryMemoryPressureMessage pressure_value;
  if (fl_value_get_type(value2) != FL_VALUE_TYPE_NULL) {
    pressure_value = static_cast<DaemonMemoryMemoryPressureMessage>(fl_value_get_int(reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value2)))));
    pressure = &pressure_value;
  }
  return daemon_memory_memory_message_new(total_bytes, available_bytes, pressure);
}

gboolean daemon_memory_memory_message_equals(DaemonMemoryMemoryMessage* a, DaemonMemoryMemoryMessage* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if (a->total_bytes != b->total_bytes) {
    return FALSE;
  }
  if ((a->available_bytes == nullptr) != (b->available_bytes == nullptr)) {
    return FALSE;
  }
  if (a->available_bytes != nullptr && *a->available_bytes != *b->available_bytes) {
    return FALSE;
  }
  if ((a->pressure == nullptr) != (b->pressure == nullptr)) {
    return FALSE;
  }
  if (a->pressure != nullptr && *a->pressure != *b->pressure) {
    return FALSE;
  }
  return TRUE;
}

guint daemon_memory_memory_message_hash(DaemonMemoryMemoryMessage* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_MESSAGE(self), 0);
  guint result = 0;
  result = result * 31 + static_cast<guint>(self->total_bytes);
  result = result * 31 + (self->available_bytes != nullptr ? static_cast<guint>(*self->available_bytes) : 0);
  result = result * 31 + (self->pressure != nullptr ? static_cast<guint>(*self->pressure) : 0);
  return result;
}

gchar* daemon_memory_memory_message_to_string(DaemonMemoryMemoryMessage* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_MESSAGE(self), NULL);
  GString* str = g_string_new("MemoryMessage(");
  g_string_append(str, "total_bytes: ");
  g_string_append_printf(str, "%" G_GINT64_FORMAT, self->total_bytes);
  g_string_append(str, ", available_bytes: ");
  if (self->available_bytes != nullptr) {
    g_string_append_printf(str, "%" G_GINT64_FORMAT, *self->available_bytes);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", pressure: ");
  if (self->pressure != nullptr) {
    g_string_append_printf(str, "%d", static_cast<int>(*self->pressure));
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ")");
  return g_string_free(str, FALSE);
}

struct _DaemonMemoryMessageCodec {
  FlStandardMessageCodec parent_instance;
};

G_DEFINE_TYPE(DaemonMemoryMessageCodec, daemon_memory_message_codec, fl_standard_message_codec_get_type())

const int daemon_memory_memory_pressure_message_type_id = 129;
const int daemon_memory_memory_message_type_id = 130;

static gboolean daemon_memory_message_codec_write_daemon_memory_memory_pressure_message(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  uint8_t type = daemon_memory_memory_pressure_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  return fl_standard_message_codec_write_value(codec, buffer, value, error);
}

static gboolean daemon_memory_message_codec_write_daemon_memory_memory_message(FlStandardMessageCodec* codec, GByteArray* buffer, DaemonMemoryMemoryMessage* value, GError** error) {
  uint8_t type = daemon_memory_memory_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  g_autoptr(FlValue) values = daemon_memory_memory_message_to_list(value);
  return fl_standard_message_codec_write_value(codec, buffer, values, error);
}

static gboolean daemon_memory_message_codec_write_value(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  if (fl_value_get_type(value) == FL_VALUE_TYPE_CUSTOM) {
    switch (fl_value_get_custom_type(value)) {
      case daemon_memory_memory_pressure_message_type_id:
        return daemon_memory_message_codec_write_daemon_memory_memory_pressure_message(codec, buffer, reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value))), error);
      case daemon_memory_memory_message_type_id:
        return daemon_memory_message_codec_write_daemon_memory_memory_message(codec, buffer, DAEMON_MEMORY_MEMORY_MESSAGE(fl_value_get_custom_value_object(value)), error);
    }
  }

  return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_memory_message_codec_parent_class)->write_value(codec, buffer, value, error);
}

static FlValue* daemon_memory_message_codec_read_daemon_memory_memory_pressure_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  return fl_value_new_custom(daemon_memory_memory_pressure_message_type_id, fl_standard_message_codec_read_value(codec, buffer, offset, error), (GDestroyNotify)fl_value_unref);
}

static FlValue* daemon_memory_message_codec_read_daemon_memory_memory_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  g_autoptr(FlValue) values = fl_standard_message_codec_read_value(codec, buffer, offset, error);
  if (values == nullptr) {
    return nullptr;
  }

  g_autoptr(DaemonMemoryMemoryMessage) value = daemon_memory_memory_message_new_from_list(values);
  if (value == nullptr) {
    g_set_error(error, FL_MESSAGE_CODEC_ERROR, FL_MESSAGE_CODEC_ERROR_FAILED, "Invalid data received for MessageData");
    return nullptr;
  }

  return fl_value_new_custom_object(daemon_memory_memory_message_type_id, G_OBJECT(value));
}

static FlValue* daemon_memory_message_codec_read_value_of_type(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, int type, GError** error) {
  switch (type) {
    case daemon_memory_memory_pressure_message_type_id:
      return daemon_memory_message_codec_read_daemon_memory_memory_pressure_message(codec, buffer, offset, error);
    case daemon_memory_memory_message_type_id:
      return daemon_memory_message_codec_read_daemon_memory_memory_message(codec, buffer, offset, error);
    default:
      return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_memory_message_codec_parent_class)->read_value_of_type(codec, buffer, offset, type, error);
  }
}

static void daemon_memory_message_codec_init(DaemonMemoryMessageCodec* self) {
}

static void daemon_memory_message_codec_class_init(DaemonMemoryMessageCodecClass* klass) {
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->write_value = daemon_memory_message_codec_write_value;
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->read_value_of_type = daemon_memory_message_codec_read_value_of_type;
}

static DaemonMemoryMessageCodec* daemon_memory_message_codec_new() {
  DaemonMemoryMessageCodec* self = DAEMON_MEMORY_MESSAGE_CODEC(g_object_new(daemon_memory_message_codec_get_type(), nullptr));
  return self;
}

struct _DaemonMemoryMemoryHostApiReadResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonMemoryMemoryHostApiReadResponse, daemon_memory_memory_host_api_read_response, G_TYPE_OBJECT)

static void daemon_memory_memory_host_api_read_response_dispose(GObject* object) {
  DaemonMemoryMemoryHostApiReadResponse* self = DAEMON_MEMORY_MEMORY_HOST_API_READ_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_memory_memory_host_api_read_response_parent_class)->dispose(object);
}

static void daemon_memory_memory_host_api_read_response_init(DaemonMemoryMemoryHostApiReadResponse* self) {
}

static void daemon_memory_memory_host_api_read_response_class_init(DaemonMemoryMemoryHostApiReadResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_memory_memory_host_api_read_response_dispose;
}

DaemonMemoryMemoryHostApiReadResponse* daemon_memory_memory_host_api_read_response_new(DaemonMemoryMemoryMessage* return_value) {
  DaemonMemoryMemoryHostApiReadResponse* self = DAEMON_MEMORY_MEMORY_HOST_API_READ_RESPONSE(g_object_new(daemon_memory_memory_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_custom_object(daemon_memory_memory_message_type_id, G_OBJECT(return_value)) : fl_value_new_null());
  return self;
}

DaemonMemoryMemoryHostApiReadResponse* daemon_memory_memory_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonMemoryMemoryHostApiReadResponse* self = DAEMON_MEMORY_MEMORY_HOST_API_READ_RESPONSE(g_object_new(daemon_memory_memory_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonMemoryMemoryHostApiListenResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonMemoryMemoryHostApiListenResponse, daemon_memory_memory_host_api_listen_response, G_TYPE_OBJECT)

static void daemon_memory_memory_host_api_listen_response_dispose(GObject* object) {
  DaemonMemoryMemoryHostApiListenResponse* self = DAEMON_MEMORY_MEMORY_HOST_API_LISTEN_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_memory_memory_host_api_listen_response_parent_class)->dispose(object);
}

static void daemon_memory_memory_host_api_listen_response_init(DaemonMemoryMemoryHostApiListenResponse* self) {
}

static void daemon_memory_memory_host_api_listen_response_class_init(DaemonMemoryMemoryHostApiListenResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_memory_memory_host_api_listen_response_dispose;
}

DaemonMemoryMemoryHostApiListenResponse* daemon_memory_memory_host_api_listen_response_new(DaemonMemoryMemoryMessage* return_value) {
  DaemonMemoryMemoryHostApiListenResponse* self = DAEMON_MEMORY_MEMORY_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_memory_memory_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_custom_object(daemon_memory_memory_message_type_id, G_OBJECT(return_value)) : fl_value_new_null());
  return self;
}

DaemonMemoryMemoryHostApiListenResponse* daemon_memory_memory_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonMemoryMemoryHostApiListenResponse* self = DAEMON_MEMORY_MEMORY_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_memory_memory_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonMemoryMemoryHostApi {
  GObject parent_instance;

  const DaemonMemoryMemoryHostApiVTable* vtable;
  gpointer user_data;
  GDestroyNotify user_data_free_func;
};

G_DEFINE_TYPE(DaemonMemoryMemoryHostApi, daemon_memory_memory_host_api, G_TYPE_OBJECT)

static void daemon_memory_memory_host_api_dispose(GObject* object) {
  DaemonMemoryMemoryHostApi* self = DAEMON_MEMORY_MEMORY_HOST_API(object);
  if (self->user_data != nullptr) {
    self->user_data_free_func(self->user_data);
  }
  self->user_data = nullptr;
  G_OBJECT_CLASS(daemon_memory_memory_host_api_parent_class)->dispose(object);
}

static void daemon_memory_memory_host_api_init(DaemonMemoryMemoryHostApi* self) {
}

static void daemon_memory_memory_host_api_class_init(DaemonMemoryMemoryHostApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_memory_memory_host_api_dispose;
}

static DaemonMemoryMemoryHostApi* daemon_memory_memory_host_api_new(const DaemonMemoryMemoryHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  DaemonMemoryMemoryHostApi* self = DAEMON_MEMORY_MEMORY_HOST_API(g_object_new(daemon_memory_memory_host_api_get_type(), nullptr));
  self->vtable = vtable;
  self->user_data = user_data;
  self->user_data_free_func = user_data_free_func;
  return self;
}

static void daemon_memory_memory_host_api_read_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonMemoryMemoryHostApi* self = DAEMON_MEMORY_MEMORY_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->read == nullptr) {
    return;
  }

  g_autoptr(DaemonMemoryMemoryHostApiReadResponse) response = self->vtable->read(self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "MemoryHostApi", "read");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "MemoryHostApi", "read", error->message);
  }
}

static void daemon_memory_memory_host_api_listen_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonMemoryMemoryHostApi* self = DAEMON_MEMORY_MEMORY_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->listen == nullptr) {
    return;
  }

  FlValue* value0 = fl_value_get_list_value(message_, 0);
  gboolean is_listening = fl_value_get_bool(value0);
  g_autoptr(DaemonMemoryMemoryHostApiListenResponse) response = self->vtable->listen(is_listening, self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "MemoryHostApi", "listen");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "MemoryHostApi", "listen", error->message);
  }
}

void daemon_memory_memory_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonMemoryMemoryHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  g_autoptr(DaemonMemoryMemoryHostApi) api_data = daemon_memory_memory_host_api_new(vtable, user_data, user_data_free_func);

  g_autoptr(DaemonMemoryMessageCodec) codec = daemon_memory_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.MemoryHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, daemon_memory_memory_host_api_read_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.MemoryHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, daemon_memory_memory_host_api_listen_cb, g_object_ref(api_data), g_object_unref);
}

void daemon_memory_memory_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");

  g_autoptr(DaemonMemoryMessageCodec) codec = daemon_memory_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.MemoryHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.MemoryHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, nullptr, nullptr, nullptr);
}

struct _DaemonMemoryMemoryFlutterApi {
  GObject parent_instance;

  FlBinaryMessenger* messenger;
  gchar *suffix;
};

G_DEFINE_TYPE(DaemonMemoryMemoryFlutterApi, daemon_memory_memory_flutter_api, G_TYPE_OBJECT)

static void daemon_memory_memory_flutter_api_dispose(GObject* object) {
  DaemonMemoryMemoryFlutterApi* self = DAEMON_MEMORY_MEMORY_FLUTTER_API(object);
  g_clear_object(&self->messenger);
  g_clear_pointer(&self->suffix, g_free);
  G_OBJECT_CLASS(daemon_memory_memory_flutter_api_parent_class)->dispose(object);
}

static void daemon_memory_memory_flutter_api_init(DaemonMemoryMemoryFlutterApi* self) {
}

static void daemon_memory_memory_flutter_api_class_init(DaemonMemoryMemoryFlutterApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_memory_memory_flutter_api_dispose;
}

DaemonMemoryMemoryFlutterApi* daemon_memory_memory_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix) {
  DaemonMemoryMemoryFlutterApi* self = DAEMON_MEMORY_MEMORY_FLUTTER_API(g_object_new(daemon_memory_memory_flutter_api_get_type(), nullptr));
  self->messenger = FL_BINARY_MESSENGER(g_object_ref(messenger));
  self->suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  return self;
}

struct _DaemonMemoryMemoryFlutterApiChangedResponse {
  GObject parent_instance;

  FlValue* error;
};

G_DEFINE_TYPE(DaemonMemoryMemoryFlutterApiChangedResponse, daemon_memory_memory_flutter_api_changed_response, G_TYPE_OBJECT)

static void daemon_memory_memory_flutter_api_changed_response_dispose(GObject* object) {
  DaemonMemoryMemoryFlutterApiChangedResponse* self = DAEMON_MEMORY_MEMORY_FLUTTER_API_CHANGED_RESPONSE(object);
  g_clear_pointer(&self->error, fl_value_unref);
  G_OBJECT_CLASS(daemon_memory_memory_flutter_api_changed_response_parent_class)->dispose(object);
}

static void daemon_memory_memory_flutter_api_changed_response_init(DaemonMemoryMemoryFlutterApiChangedResponse* self) {
}

static void daemon_memory_memory_flutter_api_changed_response_class_init(DaemonMemoryMemoryFlutterApiChangedResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_memory_memory_flutter_api_changed_response_dispose;
}

static DaemonMemoryMemoryFlutterApiChangedResponse* daemon_memory_memory_flutter_api_changed_response_new(FlValue* response) {
  DaemonMemoryMemoryFlutterApiChangedResponse* self = DAEMON_MEMORY_MEMORY_FLUTTER_API_CHANGED_RESPONSE(g_object_new(daemon_memory_memory_flutter_api_changed_response_get_type(), nullptr));
  if (fl_value_get_length(response) > 1) {
    self->error = fl_value_ref(response);
  }
  return self;
}

gboolean daemon_memory_memory_flutter_api_changed_response_is_error(DaemonMemoryMemoryFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_FLUTTER_API_CHANGED_RESPONSE(self), FALSE);
  return self->error != nullptr;
}

const gchar* daemon_memory_memory_flutter_api_changed_response_get_error_code(DaemonMemoryMemoryFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_memory_memory_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 0));
}

const gchar* daemon_memory_memory_flutter_api_changed_response_get_error_message(DaemonMemoryMemoryFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_memory_memory_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 1));
}

FlValue* daemon_memory_memory_flutter_api_changed_response_get_error_details(DaemonMemoryMemoryFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_MEMORY_IS_MEMORY_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_memory_memory_flutter_api_changed_response_is_error(self));
  return fl_value_get_list_value(self->error, 2);
}

static void daemon_memory_memory_flutter_api_changed_cb(GObject* object, GAsyncResult* result, gpointer user_data) {
  GTask* task = G_TASK(user_data);
  g_task_return_pointer(task, result, g_object_unref);
}

void daemon_memory_memory_flutter_api_changed(DaemonMemoryMemoryFlutterApi* self, DaemonMemoryMemoryMessage* value, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data) {
  g_autoptr(FlValue) args = fl_value_new_list();
  fl_value_append_take(args, fl_value_new_custom_object(daemon_memory_memory_message_type_id, G_OBJECT(value)));
  g_autofree gchar* channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.MemoryFlutterApi.changed%s", self->suffix);
  g_autoptr(DaemonMemoryMessageCodec) codec = daemon_memory_message_codec_new();
  FlBasicMessageChannel* channel = fl_basic_message_channel_new(self->messenger, channel_name, FL_MESSAGE_CODEC(codec));
  GTask* task = g_task_new(self, cancellable, callback, user_data);
  g_task_set_task_data(task, channel, g_object_unref);
  fl_basic_message_channel_send(channel, args, cancellable, daemon_memory_memory_flutter_api_changed_cb, task);
}

DaemonMemoryMemoryFlutterApiChangedResponse* daemon_memory_memory_flutter_api_changed_finish(DaemonMemoryMemoryFlutterApi* self, GAsyncResult* result, GError** error) {
  g_autoptr(GTask) task = G_TASK(result);
  GAsyncResult* r = G_ASYNC_RESULT(g_task_propagate_pointer(task, nullptr));
  FlBasicMessageChannel* channel = FL_BASIC_MESSAGE_CHANNEL(g_task_get_task_data(task));
  g_autoptr(FlValue) response = fl_basic_message_channel_send_finish(channel, r, error);
  if (response == nullptr) {
    return nullptr;
  }
  return daemon_memory_memory_flutter_api_changed_response_new(response);
}
