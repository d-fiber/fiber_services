#include <cmath>

#include <string.h>
#include "cpu.g.h"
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

struct _DaemonCpuCpuMessage {
  GObject parent_instance;

  int64_t cores;
  gchar* model;
  DaemonCpuCpuArchitectureMessage architecture;
  double* load;
};

G_DEFINE_TYPE(DaemonCpuCpuMessage, daemon_cpu_cpu_message, G_TYPE_OBJECT)

static void daemon_cpu_cpu_message_dispose(GObject* object) {
  DaemonCpuCpuMessage* self = DAEMON_CPU_CPU_MESSAGE(object);
  g_clear_pointer(&self->model, g_free);
  g_clear_pointer(&self->load, g_free);
  G_OBJECT_CLASS(daemon_cpu_cpu_message_parent_class)->dispose(object);
}

static void daemon_cpu_cpu_message_init(DaemonCpuCpuMessage* self) {
}

static void daemon_cpu_cpu_message_class_init(DaemonCpuCpuMessageClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_cpu_cpu_message_dispose;
}

DaemonCpuCpuMessage* daemon_cpu_cpu_message_new(int64_t cores, const gchar* model, DaemonCpuCpuArchitectureMessage architecture, double* load) {
  DaemonCpuCpuMessage* self = DAEMON_CPU_CPU_MESSAGE(g_object_new(daemon_cpu_cpu_message_get_type(), nullptr));
  self->cores = cores;
  self->model = g_strdup(model);
  self->architecture = architecture;
  if (load != nullptr) {
    self->load = static_cast<double*>(malloc(sizeof(double)));
    *self->load = *load;
  }
  else {
    self->load = nullptr;
  }
  return self;
}

int64_t daemon_cpu_cpu_message_get_cores(DaemonCpuCpuMessage* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_MESSAGE(self), 0);
  return self->cores;
}

const gchar* daemon_cpu_cpu_message_get_model(DaemonCpuCpuMessage* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_MESSAGE(self), nullptr);
  return self->model;
}

DaemonCpuCpuArchitectureMessage daemon_cpu_cpu_message_get_architecture(DaemonCpuCpuMessage* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_MESSAGE(self), static_cast<DaemonCpuCpuArchitectureMessage>(0));
  return self->architecture;
}

double* daemon_cpu_cpu_message_get_load(DaemonCpuCpuMessage* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_MESSAGE(self), nullptr);
  return self->load;
}

static FlValue* daemon_cpu_cpu_message_to_list(DaemonCpuCpuMessage* self) {
  FlValue* values = fl_value_new_list();
  fl_value_append_take(values, fl_value_new_int(self->cores));
  fl_value_append_take(values, fl_value_new_string(self->model));
  fl_value_append_take(values, fl_value_new_custom(daemon_cpu_cpu_architecture_message_type_id, fl_value_new_int(self->architecture), (GDestroyNotify)fl_value_unref));
  fl_value_append_take(values, self->load != nullptr ? fl_value_new_float(*self->load) : fl_value_new_null());
  return values;
}

static DaemonCpuCpuMessage* daemon_cpu_cpu_message_new_from_list(FlValue* values) {
  FlValue* value0 = fl_value_get_list_value(values, 0);
  int64_t cores = fl_value_get_int(value0);
  FlValue* value1 = fl_value_get_list_value(values, 1);
  const gchar* model = fl_value_get_string(value1);
  FlValue* value2 = fl_value_get_list_value(values, 2);
  DaemonCpuCpuArchitectureMessage architecture = static_cast<DaemonCpuCpuArchitectureMessage>(fl_value_get_int(reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value2)))));
  FlValue* value3 = fl_value_get_list_value(values, 3);
  double* load = nullptr;
  double load_value;
  if (fl_value_get_type(value3) != FL_VALUE_TYPE_NULL) {
    load_value = fl_value_get_float(value3);
    load = &load_value;
  }
  return daemon_cpu_cpu_message_new(cores, model, architecture, load);
}

gboolean daemon_cpu_cpu_message_equals(DaemonCpuCpuMessage* a, DaemonCpuCpuMessage* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if (a->cores != b->cores) {
    return FALSE;
  }
  if (g_strcmp0(a->model, b->model) != 0) {
    return FALSE;
  }
  if (a->architecture != b->architecture) {
    return FALSE;
  }
  if ((a->load == nullptr) != (b->load == nullptr)) {
    return FALSE;
  }
  if (a->load != nullptr && !flpigeon_equals_double(*a->load, *b->load)) {
    return FALSE;
  }
  return TRUE;
}

guint daemon_cpu_cpu_message_hash(DaemonCpuCpuMessage* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_MESSAGE(self), 0);
  guint result = 0;
  result = result * 31 + static_cast<guint>(self->cores);
  result = result * 31 + (self->model != nullptr ? g_str_hash(self->model) : 0);
  result = result * 31 + static_cast<guint>(self->architecture);
  result = result * 31 + (self->load != nullptr ? flpigeon_hash_double(*self->load) : 0);
  return result;
}

gchar* daemon_cpu_cpu_message_to_string(DaemonCpuCpuMessage* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_MESSAGE(self), NULL);
  GString* str = g_string_new("CpuMessage(");
  g_string_append(str, "cores: ");
  g_string_append_printf(str, "%" G_GINT64_FORMAT, self->cores);
  g_string_append(str, ", model: ");
  if (self->model != nullptr) {
    g_string_append_printf(str, "\"%s\"", self->model);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", architecture: ");
  g_string_append_printf(str, "%d", static_cast<int>(self->architecture));
  g_string_append(str, ", load: ");
  if (self->load != nullptr) {
    g_string_append_printf(str, "%g", *self->load);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ")");
  return g_string_free(str, FALSE);
}

struct _DaemonCpuMessageCodec {
  FlStandardMessageCodec parent_instance;
};

G_DEFINE_TYPE(DaemonCpuMessageCodec, daemon_cpu_message_codec, fl_standard_message_codec_get_type())

const int daemon_cpu_cpu_architecture_message_type_id = 129;
const int daemon_cpu_cpu_message_type_id = 130;

static gboolean daemon_cpu_message_codec_write_daemon_cpu_cpu_architecture_message(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  uint8_t type = daemon_cpu_cpu_architecture_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  return fl_standard_message_codec_write_value(codec, buffer, value, error);
}

static gboolean daemon_cpu_message_codec_write_daemon_cpu_cpu_message(FlStandardMessageCodec* codec, GByteArray* buffer, DaemonCpuCpuMessage* value, GError** error) {
  uint8_t type = daemon_cpu_cpu_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  g_autoptr(FlValue) values = daemon_cpu_cpu_message_to_list(value);
  return fl_standard_message_codec_write_value(codec, buffer, values, error);
}

static gboolean daemon_cpu_message_codec_write_value(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  if (fl_value_get_type(value) == FL_VALUE_TYPE_CUSTOM) {
    switch (fl_value_get_custom_type(value)) {
      case daemon_cpu_cpu_architecture_message_type_id:
        return daemon_cpu_message_codec_write_daemon_cpu_cpu_architecture_message(codec, buffer, reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value))), error);
      case daemon_cpu_cpu_message_type_id:
        return daemon_cpu_message_codec_write_daemon_cpu_cpu_message(codec, buffer, DAEMON_CPU_CPU_MESSAGE(fl_value_get_custom_value_object(value)), error);
    }
  }

  return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_cpu_message_codec_parent_class)->write_value(codec, buffer, value, error);
}

static FlValue* daemon_cpu_message_codec_read_daemon_cpu_cpu_architecture_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  return fl_value_new_custom(daemon_cpu_cpu_architecture_message_type_id, fl_standard_message_codec_read_value(codec, buffer, offset, error), (GDestroyNotify)fl_value_unref);
}

static FlValue* daemon_cpu_message_codec_read_daemon_cpu_cpu_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  g_autoptr(FlValue) values = fl_standard_message_codec_read_value(codec, buffer, offset, error);
  if (values == nullptr) {
    return nullptr;
  }

  g_autoptr(DaemonCpuCpuMessage) value = daemon_cpu_cpu_message_new_from_list(values);
  if (value == nullptr) {
    g_set_error(error, FL_MESSAGE_CODEC_ERROR, FL_MESSAGE_CODEC_ERROR_FAILED, "Invalid data received for MessageData");
    return nullptr;
  }

  return fl_value_new_custom_object(daemon_cpu_cpu_message_type_id, G_OBJECT(value));
}

static FlValue* daemon_cpu_message_codec_read_value_of_type(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, int type, GError** error) {
  switch (type) {
    case daemon_cpu_cpu_architecture_message_type_id:
      return daemon_cpu_message_codec_read_daemon_cpu_cpu_architecture_message(codec, buffer, offset, error);
    case daemon_cpu_cpu_message_type_id:
      return daemon_cpu_message_codec_read_daemon_cpu_cpu_message(codec, buffer, offset, error);
    default:
      return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_cpu_message_codec_parent_class)->read_value_of_type(codec, buffer, offset, type, error);
  }
}

static void daemon_cpu_message_codec_init(DaemonCpuMessageCodec* self) {
}

static void daemon_cpu_message_codec_class_init(DaemonCpuMessageCodecClass* klass) {
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->write_value = daemon_cpu_message_codec_write_value;
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->read_value_of_type = daemon_cpu_message_codec_read_value_of_type;
}

static DaemonCpuMessageCodec* daemon_cpu_message_codec_new() {
  DaemonCpuMessageCodec* self = DAEMON_CPU_MESSAGE_CODEC(g_object_new(daemon_cpu_message_codec_get_type(), nullptr));
  return self;
}

struct _DaemonCpuCpuHostApiReadResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonCpuCpuHostApiReadResponse, daemon_cpu_cpu_host_api_read_response, G_TYPE_OBJECT)

static void daemon_cpu_cpu_host_api_read_response_dispose(GObject* object) {
  DaemonCpuCpuHostApiReadResponse* self = DAEMON_CPU_CPU_HOST_API_READ_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_cpu_cpu_host_api_read_response_parent_class)->dispose(object);
}

static void daemon_cpu_cpu_host_api_read_response_init(DaemonCpuCpuHostApiReadResponse* self) {
}

static void daemon_cpu_cpu_host_api_read_response_class_init(DaemonCpuCpuHostApiReadResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_cpu_cpu_host_api_read_response_dispose;
}

DaemonCpuCpuHostApiReadResponse* daemon_cpu_cpu_host_api_read_response_new(DaemonCpuCpuMessage* return_value) {
  DaemonCpuCpuHostApiReadResponse* self = DAEMON_CPU_CPU_HOST_API_READ_RESPONSE(g_object_new(daemon_cpu_cpu_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_custom_object(daemon_cpu_cpu_message_type_id, G_OBJECT(return_value)) : fl_value_new_null());
  return self;
}

DaemonCpuCpuHostApiReadResponse* daemon_cpu_cpu_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonCpuCpuHostApiReadResponse* self = DAEMON_CPU_CPU_HOST_API_READ_RESPONSE(g_object_new(daemon_cpu_cpu_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonCpuCpuHostApiListenResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonCpuCpuHostApiListenResponse, daemon_cpu_cpu_host_api_listen_response, G_TYPE_OBJECT)

static void daemon_cpu_cpu_host_api_listen_response_dispose(GObject* object) {
  DaemonCpuCpuHostApiListenResponse* self = DAEMON_CPU_CPU_HOST_API_LISTEN_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_cpu_cpu_host_api_listen_response_parent_class)->dispose(object);
}

static void daemon_cpu_cpu_host_api_listen_response_init(DaemonCpuCpuHostApiListenResponse* self) {
}

static void daemon_cpu_cpu_host_api_listen_response_class_init(DaemonCpuCpuHostApiListenResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_cpu_cpu_host_api_listen_response_dispose;
}

DaemonCpuCpuHostApiListenResponse* daemon_cpu_cpu_host_api_listen_response_new(DaemonCpuCpuMessage* return_value) {
  DaemonCpuCpuHostApiListenResponse* self = DAEMON_CPU_CPU_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_cpu_cpu_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_custom_object(daemon_cpu_cpu_message_type_id, G_OBJECT(return_value)) : fl_value_new_null());
  return self;
}

DaemonCpuCpuHostApiListenResponse* daemon_cpu_cpu_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonCpuCpuHostApiListenResponse* self = DAEMON_CPU_CPU_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_cpu_cpu_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonCpuCpuHostApi {
  GObject parent_instance;

  const DaemonCpuCpuHostApiVTable* vtable;
  gpointer user_data;
  GDestroyNotify user_data_free_func;
};

G_DEFINE_TYPE(DaemonCpuCpuHostApi, daemon_cpu_cpu_host_api, G_TYPE_OBJECT)

static void daemon_cpu_cpu_host_api_dispose(GObject* object) {
  DaemonCpuCpuHostApi* self = DAEMON_CPU_CPU_HOST_API(object);
  if (self->user_data != nullptr) {
    self->user_data_free_func(self->user_data);
  }
  self->user_data = nullptr;
  G_OBJECT_CLASS(daemon_cpu_cpu_host_api_parent_class)->dispose(object);
}

static void daemon_cpu_cpu_host_api_init(DaemonCpuCpuHostApi* self) {
}

static void daemon_cpu_cpu_host_api_class_init(DaemonCpuCpuHostApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_cpu_cpu_host_api_dispose;
}

static DaemonCpuCpuHostApi* daemon_cpu_cpu_host_api_new(const DaemonCpuCpuHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  DaemonCpuCpuHostApi* self = DAEMON_CPU_CPU_HOST_API(g_object_new(daemon_cpu_cpu_host_api_get_type(), nullptr));
  self->vtable = vtable;
  self->user_data = user_data;
  self->user_data_free_func = user_data_free_func;
  return self;
}

static void daemon_cpu_cpu_host_api_read_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonCpuCpuHostApi* self = DAEMON_CPU_CPU_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->read == nullptr) {
    return;
  }

  g_autoptr(DaemonCpuCpuHostApiReadResponse) response = self->vtable->read(self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "CpuHostApi", "read");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "CpuHostApi", "read", error->message);
  }
}

static void daemon_cpu_cpu_host_api_listen_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonCpuCpuHostApi* self = DAEMON_CPU_CPU_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->listen == nullptr) {
    return;
  }

  FlValue* value0 = fl_value_get_list_value(message_, 0);
  gboolean is_listening = fl_value_get_bool(value0);
  g_autoptr(DaemonCpuCpuHostApiListenResponse) response = self->vtable->listen(is_listening, self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "CpuHostApi", "listen");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "CpuHostApi", "listen", error->message);
  }
}

void daemon_cpu_cpu_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonCpuCpuHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  g_autoptr(DaemonCpuCpuHostApi) api_data = daemon_cpu_cpu_host_api_new(vtable, user_data, user_data_free_func);

  g_autoptr(DaemonCpuMessageCodec) codec = daemon_cpu_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.CpuHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, daemon_cpu_cpu_host_api_read_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.CpuHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, daemon_cpu_cpu_host_api_listen_cb, g_object_ref(api_data), g_object_unref);
}

void daemon_cpu_cpu_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");

  g_autoptr(DaemonCpuMessageCodec) codec = daemon_cpu_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.CpuHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.CpuHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, nullptr, nullptr, nullptr);
}

struct _DaemonCpuCpuFlutterApi {
  GObject parent_instance;

  FlBinaryMessenger* messenger;
  gchar *suffix;
};

G_DEFINE_TYPE(DaemonCpuCpuFlutterApi, daemon_cpu_cpu_flutter_api, G_TYPE_OBJECT)

static void daemon_cpu_cpu_flutter_api_dispose(GObject* object) {
  DaemonCpuCpuFlutterApi* self = DAEMON_CPU_CPU_FLUTTER_API(object);
  g_clear_object(&self->messenger);
  g_clear_pointer(&self->suffix, g_free);
  G_OBJECT_CLASS(daemon_cpu_cpu_flutter_api_parent_class)->dispose(object);
}

static void daemon_cpu_cpu_flutter_api_init(DaemonCpuCpuFlutterApi* self) {
}

static void daemon_cpu_cpu_flutter_api_class_init(DaemonCpuCpuFlutterApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_cpu_cpu_flutter_api_dispose;
}

DaemonCpuCpuFlutterApi* daemon_cpu_cpu_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix) {
  DaemonCpuCpuFlutterApi* self = DAEMON_CPU_CPU_FLUTTER_API(g_object_new(daemon_cpu_cpu_flutter_api_get_type(), nullptr));
  self->messenger = FL_BINARY_MESSENGER(g_object_ref(messenger));
  self->suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  return self;
}

struct _DaemonCpuCpuFlutterApiChangedResponse {
  GObject parent_instance;

  FlValue* error;
};

G_DEFINE_TYPE(DaemonCpuCpuFlutterApiChangedResponse, daemon_cpu_cpu_flutter_api_changed_response, G_TYPE_OBJECT)

static void daemon_cpu_cpu_flutter_api_changed_response_dispose(GObject* object) {
  DaemonCpuCpuFlutterApiChangedResponse* self = DAEMON_CPU_CPU_FLUTTER_API_CHANGED_RESPONSE(object);
  g_clear_pointer(&self->error, fl_value_unref);
  G_OBJECT_CLASS(daemon_cpu_cpu_flutter_api_changed_response_parent_class)->dispose(object);
}

static void daemon_cpu_cpu_flutter_api_changed_response_init(DaemonCpuCpuFlutterApiChangedResponse* self) {
}

static void daemon_cpu_cpu_flutter_api_changed_response_class_init(DaemonCpuCpuFlutterApiChangedResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_cpu_cpu_flutter_api_changed_response_dispose;
}

static DaemonCpuCpuFlutterApiChangedResponse* daemon_cpu_cpu_flutter_api_changed_response_new(FlValue* response) {
  DaemonCpuCpuFlutterApiChangedResponse* self = DAEMON_CPU_CPU_FLUTTER_API_CHANGED_RESPONSE(g_object_new(daemon_cpu_cpu_flutter_api_changed_response_get_type(), nullptr));
  if (fl_value_get_length(response) > 1) {
    self->error = fl_value_ref(response);
  }
  return self;
}

gboolean daemon_cpu_cpu_flutter_api_changed_response_is_error(DaemonCpuCpuFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_FLUTTER_API_CHANGED_RESPONSE(self), FALSE);
  return self->error != nullptr;
}

const gchar* daemon_cpu_cpu_flutter_api_changed_response_get_error_code(DaemonCpuCpuFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_cpu_cpu_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 0));
}

const gchar* daemon_cpu_cpu_flutter_api_changed_response_get_error_message(DaemonCpuCpuFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_cpu_cpu_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 1));
}

FlValue* daemon_cpu_cpu_flutter_api_changed_response_get_error_details(DaemonCpuCpuFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_CPU_IS_CPU_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_cpu_cpu_flutter_api_changed_response_is_error(self));
  return fl_value_get_list_value(self->error, 2);
}

static void daemon_cpu_cpu_flutter_api_changed_cb(GObject* object, GAsyncResult* result, gpointer user_data) {
  GTask* task = G_TASK(user_data);
  g_task_return_pointer(task, result, g_object_unref);
}

void daemon_cpu_cpu_flutter_api_changed(DaemonCpuCpuFlutterApi* self, DaemonCpuCpuMessage* value, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data) {
  g_autoptr(FlValue) args = fl_value_new_list();
  fl_value_append_take(args, fl_value_new_custom_object(daemon_cpu_cpu_message_type_id, G_OBJECT(value)));
  g_autofree gchar* channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.CpuFlutterApi.changed%s", self->suffix);
  g_autoptr(DaemonCpuMessageCodec) codec = daemon_cpu_message_codec_new();
  FlBasicMessageChannel* channel = fl_basic_message_channel_new(self->messenger, channel_name, FL_MESSAGE_CODEC(codec));
  GTask* task = g_task_new(self, cancellable, callback, user_data);
  g_task_set_task_data(task, channel, g_object_unref);
  fl_basic_message_channel_send(channel, args, cancellable, daemon_cpu_cpu_flutter_api_changed_cb, task);
}

DaemonCpuCpuFlutterApiChangedResponse* daemon_cpu_cpu_flutter_api_changed_finish(DaemonCpuCpuFlutterApi* self, GAsyncResult* result, GError** error) {
  g_autoptr(GTask) task = G_TASK(result);
  GAsyncResult* r = G_ASYNC_RESULT(g_task_propagate_pointer(task, nullptr));
  FlBasicMessageChannel* channel = FL_BASIC_MESSAGE_CHANNEL(g_task_get_task_data(task));
  g_autoptr(FlValue) response = fl_basic_message_channel_send_finish(channel, r, error);
  if (response == nullptr) {
    return nullptr;
  }
  return daemon_cpu_cpu_flutter_api_changed_response_new(response);
}
