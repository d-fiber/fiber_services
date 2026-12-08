#include <cmath>

#include <string.h>
#include "storage.g.h"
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

struct _DaemonStorageStorageMessage {
  GObject parent_instance;

  int64_t total_bytes;
  int64_t free_bytes;
};

G_DEFINE_TYPE(DaemonStorageStorageMessage, daemon_storage_storage_message, G_TYPE_OBJECT)

static void daemon_storage_storage_message_dispose(GObject* object) {
  G_OBJECT_CLASS(daemon_storage_storage_message_parent_class)->dispose(object);
}

static void daemon_storage_storage_message_init(DaemonStorageStorageMessage* self) {
}

static void daemon_storage_storage_message_class_init(DaemonStorageStorageMessageClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_storage_storage_message_dispose;
}

DaemonStorageStorageMessage* daemon_storage_storage_message_new(int64_t total_bytes, int64_t free_bytes) {
  DaemonStorageStorageMessage* self = DAEMON_STORAGE_STORAGE_MESSAGE(g_object_new(daemon_storage_storage_message_get_type(), nullptr));
  self->total_bytes = total_bytes;
  self->free_bytes = free_bytes;
  return self;
}

int64_t daemon_storage_storage_message_get_total_bytes(DaemonStorageStorageMessage* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_MESSAGE(self), 0);
  return self->total_bytes;
}

int64_t daemon_storage_storage_message_get_free_bytes(DaemonStorageStorageMessage* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_MESSAGE(self), 0);
  return self->free_bytes;
}

static FlValue* daemon_storage_storage_message_to_list(DaemonStorageStorageMessage* self) {
  FlValue* values = fl_value_new_list();
  fl_value_append_take(values, fl_value_new_int(self->total_bytes));
  fl_value_append_take(values, fl_value_new_int(self->free_bytes));
  return values;
}

static DaemonStorageStorageMessage* daemon_storage_storage_message_new_from_list(FlValue* values) {
  FlValue* value0 = fl_value_get_list_value(values, 0);
  int64_t total_bytes = fl_value_get_int(value0);
  FlValue* value1 = fl_value_get_list_value(values, 1);
  int64_t free_bytes = fl_value_get_int(value1);
  return daemon_storage_storage_message_new(total_bytes, free_bytes);
}

gboolean daemon_storage_storage_message_equals(DaemonStorageStorageMessage* a, DaemonStorageStorageMessage* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if (a->total_bytes != b->total_bytes) {
    return FALSE;
  }
  if (a->free_bytes != b->free_bytes) {
    return FALSE;
  }
  return TRUE;
}

guint daemon_storage_storage_message_hash(DaemonStorageStorageMessage* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_MESSAGE(self), 0);
  guint result = 0;
  result = result * 31 + static_cast<guint>(self->total_bytes);
  result = result * 31 + static_cast<guint>(self->free_bytes);
  return result;
}

gchar* daemon_storage_storage_message_to_string(DaemonStorageStorageMessage* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_MESSAGE(self), NULL);
  GString* str = g_string_new("StorageMessage(");
  g_string_append(str, "total_bytes: ");
  g_string_append_printf(str, "%" G_GINT64_FORMAT, self->total_bytes);
  g_string_append(str, ", free_bytes: ");
  g_string_append_printf(str, "%" G_GINT64_FORMAT, self->free_bytes);
  g_string_append(str, ")");
  return g_string_free(str, FALSE);
}

struct _DaemonStorageMessageCodec {
  FlStandardMessageCodec parent_instance;
};

G_DEFINE_TYPE(DaemonStorageMessageCodec, daemon_storage_message_codec, fl_standard_message_codec_get_type())

const int daemon_storage_storage_message_type_id = 129;

static gboolean daemon_storage_message_codec_write_daemon_storage_storage_message(FlStandardMessageCodec* codec, GByteArray* buffer, DaemonStorageStorageMessage* value, GError** error) {
  uint8_t type = daemon_storage_storage_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  g_autoptr(FlValue) values = daemon_storage_storage_message_to_list(value);
  return fl_standard_message_codec_write_value(codec, buffer, values, error);
}

static gboolean daemon_storage_message_codec_write_value(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  if (fl_value_get_type(value) == FL_VALUE_TYPE_CUSTOM) {
    switch (fl_value_get_custom_type(value)) {
      case daemon_storage_storage_message_type_id:
        return daemon_storage_message_codec_write_daemon_storage_storage_message(codec, buffer, DAEMON_STORAGE_STORAGE_MESSAGE(fl_value_get_custom_value_object(value)), error);
    }
  }

  return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_storage_message_codec_parent_class)->write_value(codec, buffer, value, error);
}

static FlValue* daemon_storage_message_codec_read_daemon_storage_storage_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  g_autoptr(FlValue) values = fl_standard_message_codec_read_value(codec, buffer, offset, error);
  if (values == nullptr) {
    return nullptr;
  }

  g_autoptr(DaemonStorageStorageMessage) value = daemon_storage_storage_message_new_from_list(values);
  if (value == nullptr) {
    g_set_error(error, FL_MESSAGE_CODEC_ERROR, FL_MESSAGE_CODEC_ERROR_FAILED, "Invalid data received for MessageData");
    return nullptr;
  }

  return fl_value_new_custom_object(daemon_storage_storage_message_type_id, G_OBJECT(value));
}

static FlValue* daemon_storage_message_codec_read_value_of_type(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, int type, GError** error) {
  switch (type) {
    case daemon_storage_storage_message_type_id:
      return daemon_storage_message_codec_read_daemon_storage_storage_message(codec, buffer, offset, error);
    default:
      return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_storage_message_codec_parent_class)->read_value_of_type(codec, buffer, offset, type, error);
  }
}

static void daemon_storage_message_codec_init(DaemonStorageMessageCodec* self) {
}

static void daemon_storage_message_codec_class_init(DaemonStorageMessageCodecClass* klass) {
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->write_value = daemon_storage_message_codec_write_value;
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->read_value_of_type = daemon_storage_message_codec_read_value_of_type;
}

static DaemonStorageMessageCodec* daemon_storage_message_codec_new() {
  DaemonStorageMessageCodec* self = DAEMON_STORAGE_MESSAGE_CODEC(g_object_new(daemon_storage_message_codec_get_type(), nullptr));
  return self;
}

struct _DaemonStorageStorageHostApiReadResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonStorageStorageHostApiReadResponse, daemon_storage_storage_host_api_read_response, G_TYPE_OBJECT)

static void daemon_storage_storage_host_api_read_response_dispose(GObject* object) {
  DaemonStorageStorageHostApiReadResponse* self = DAEMON_STORAGE_STORAGE_HOST_API_READ_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_storage_storage_host_api_read_response_parent_class)->dispose(object);
}

static void daemon_storage_storage_host_api_read_response_init(DaemonStorageStorageHostApiReadResponse* self) {
}

static void daemon_storage_storage_host_api_read_response_class_init(DaemonStorageStorageHostApiReadResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_storage_storage_host_api_read_response_dispose;
}

DaemonStorageStorageHostApiReadResponse* daemon_storage_storage_host_api_read_response_new(DaemonStorageStorageMessage* return_value) {
  DaemonStorageStorageHostApiReadResponse* self = DAEMON_STORAGE_STORAGE_HOST_API_READ_RESPONSE(g_object_new(daemon_storage_storage_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_custom_object(daemon_storage_storage_message_type_id, G_OBJECT(return_value)) : fl_value_new_null());
  return self;
}

DaemonStorageStorageHostApiReadResponse* daemon_storage_storage_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonStorageStorageHostApiReadResponse* self = DAEMON_STORAGE_STORAGE_HOST_API_READ_RESPONSE(g_object_new(daemon_storage_storage_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonStorageStorageHostApiListenResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonStorageStorageHostApiListenResponse, daemon_storage_storage_host_api_listen_response, G_TYPE_OBJECT)

static void daemon_storage_storage_host_api_listen_response_dispose(GObject* object) {
  DaemonStorageStorageHostApiListenResponse* self = DAEMON_STORAGE_STORAGE_HOST_API_LISTEN_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_storage_storage_host_api_listen_response_parent_class)->dispose(object);
}

static void daemon_storage_storage_host_api_listen_response_init(DaemonStorageStorageHostApiListenResponse* self) {
}

static void daemon_storage_storage_host_api_listen_response_class_init(DaemonStorageStorageHostApiListenResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_storage_storage_host_api_listen_response_dispose;
}

DaemonStorageStorageHostApiListenResponse* daemon_storage_storage_host_api_listen_response_new(DaemonStorageStorageMessage* return_value) {
  DaemonStorageStorageHostApiListenResponse* self = DAEMON_STORAGE_STORAGE_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_storage_storage_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_custom_object(daemon_storage_storage_message_type_id, G_OBJECT(return_value)) : fl_value_new_null());
  return self;
}

DaemonStorageStorageHostApiListenResponse* daemon_storage_storage_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonStorageStorageHostApiListenResponse* self = DAEMON_STORAGE_STORAGE_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_storage_storage_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonStorageStorageHostApi {
  GObject parent_instance;

  const DaemonStorageStorageHostApiVTable* vtable;
  gpointer user_data;
  GDestroyNotify user_data_free_func;
};

G_DEFINE_TYPE(DaemonStorageStorageHostApi, daemon_storage_storage_host_api, G_TYPE_OBJECT)

static void daemon_storage_storage_host_api_dispose(GObject* object) {
  DaemonStorageStorageHostApi* self = DAEMON_STORAGE_STORAGE_HOST_API(object);
  if (self->user_data != nullptr) {
    self->user_data_free_func(self->user_data);
  }
  self->user_data = nullptr;
  G_OBJECT_CLASS(daemon_storage_storage_host_api_parent_class)->dispose(object);
}

static void daemon_storage_storage_host_api_init(DaemonStorageStorageHostApi* self) {
}

static void daemon_storage_storage_host_api_class_init(DaemonStorageStorageHostApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_storage_storage_host_api_dispose;
}

static DaemonStorageStorageHostApi* daemon_storage_storage_host_api_new(const DaemonStorageStorageHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  DaemonStorageStorageHostApi* self = DAEMON_STORAGE_STORAGE_HOST_API(g_object_new(daemon_storage_storage_host_api_get_type(), nullptr));
  self->vtable = vtable;
  self->user_data = user_data;
  self->user_data_free_func = user_data_free_func;
  return self;
}

static void daemon_storage_storage_host_api_read_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonStorageStorageHostApi* self = DAEMON_STORAGE_STORAGE_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->read == nullptr) {
    return;
  }

  g_autoptr(DaemonStorageStorageHostApiReadResponse) response = self->vtable->read(self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "StorageHostApi", "read");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "StorageHostApi", "read", error->message);
  }
}

static void daemon_storage_storage_host_api_listen_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonStorageStorageHostApi* self = DAEMON_STORAGE_STORAGE_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->listen == nullptr) {
    return;
  }

  FlValue* value0 = fl_value_get_list_value(message_, 0);
  gboolean is_listening = fl_value_get_bool(value0);
  g_autoptr(DaemonStorageStorageHostApiListenResponse) response = self->vtable->listen(is_listening, self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "StorageHostApi", "listen");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "StorageHostApi", "listen", error->message);
  }
}

void daemon_storage_storage_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonStorageStorageHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  g_autoptr(DaemonStorageStorageHostApi) api_data = daemon_storage_storage_host_api_new(vtable, user_data, user_data_free_func);

  g_autoptr(DaemonStorageMessageCodec) codec = daemon_storage_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.StorageHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, daemon_storage_storage_host_api_read_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.StorageHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, daemon_storage_storage_host_api_listen_cb, g_object_ref(api_data), g_object_unref);
}

void daemon_storage_storage_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");

  g_autoptr(DaemonStorageMessageCodec) codec = daemon_storage_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.StorageHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.StorageHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, nullptr, nullptr, nullptr);
}

struct _DaemonStorageStorageFlutterApi {
  GObject parent_instance;

  FlBinaryMessenger* messenger;
  gchar *suffix;
};

G_DEFINE_TYPE(DaemonStorageStorageFlutterApi, daemon_storage_storage_flutter_api, G_TYPE_OBJECT)

static void daemon_storage_storage_flutter_api_dispose(GObject* object) {
  DaemonStorageStorageFlutterApi* self = DAEMON_STORAGE_STORAGE_FLUTTER_API(object);
  g_clear_object(&self->messenger);
  g_clear_pointer(&self->suffix, g_free);
  G_OBJECT_CLASS(daemon_storage_storage_flutter_api_parent_class)->dispose(object);
}

static void daemon_storage_storage_flutter_api_init(DaemonStorageStorageFlutterApi* self) {
}

static void daemon_storage_storage_flutter_api_class_init(DaemonStorageStorageFlutterApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_storage_storage_flutter_api_dispose;
}

DaemonStorageStorageFlutterApi* daemon_storage_storage_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix) {
  DaemonStorageStorageFlutterApi* self = DAEMON_STORAGE_STORAGE_FLUTTER_API(g_object_new(daemon_storage_storage_flutter_api_get_type(), nullptr));
  self->messenger = FL_BINARY_MESSENGER(g_object_ref(messenger));
  self->suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  return self;
}

struct _DaemonStorageStorageFlutterApiChangedResponse {
  GObject parent_instance;

  FlValue* error;
};

G_DEFINE_TYPE(DaemonStorageStorageFlutterApiChangedResponse, daemon_storage_storage_flutter_api_changed_response, G_TYPE_OBJECT)

static void daemon_storage_storage_flutter_api_changed_response_dispose(GObject* object) {
  DaemonStorageStorageFlutterApiChangedResponse* self = DAEMON_STORAGE_STORAGE_FLUTTER_API_CHANGED_RESPONSE(object);
  g_clear_pointer(&self->error, fl_value_unref);
  G_OBJECT_CLASS(daemon_storage_storage_flutter_api_changed_response_parent_class)->dispose(object);
}

static void daemon_storage_storage_flutter_api_changed_response_init(DaemonStorageStorageFlutterApiChangedResponse* self) {
}

static void daemon_storage_storage_flutter_api_changed_response_class_init(DaemonStorageStorageFlutterApiChangedResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_storage_storage_flutter_api_changed_response_dispose;
}

static DaemonStorageStorageFlutterApiChangedResponse* daemon_storage_storage_flutter_api_changed_response_new(FlValue* response) {
  DaemonStorageStorageFlutterApiChangedResponse* self = DAEMON_STORAGE_STORAGE_FLUTTER_API_CHANGED_RESPONSE(g_object_new(daemon_storage_storage_flutter_api_changed_response_get_type(), nullptr));
  if (fl_value_get_length(response) > 1) {
    self->error = fl_value_ref(response);
  }
  return self;
}

gboolean daemon_storage_storage_flutter_api_changed_response_is_error(DaemonStorageStorageFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_FLUTTER_API_CHANGED_RESPONSE(self), FALSE);
  return self->error != nullptr;
}

const gchar* daemon_storage_storage_flutter_api_changed_response_get_error_code(DaemonStorageStorageFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_storage_storage_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 0));
}

const gchar* daemon_storage_storage_flutter_api_changed_response_get_error_message(DaemonStorageStorageFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_storage_storage_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 1));
}

FlValue* daemon_storage_storage_flutter_api_changed_response_get_error_details(DaemonStorageStorageFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_STORAGE_IS_STORAGE_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_storage_storage_flutter_api_changed_response_is_error(self));
  return fl_value_get_list_value(self->error, 2);
}

static void daemon_storage_storage_flutter_api_changed_cb(GObject* object, GAsyncResult* result, gpointer user_data) {
  GTask* task = G_TASK(user_data);
  g_task_return_pointer(task, result, g_object_unref);
}

void daemon_storage_storage_flutter_api_changed(DaemonStorageStorageFlutterApi* self, DaemonStorageStorageMessage* value, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data) {
  g_autoptr(FlValue) args = fl_value_new_list();
  fl_value_append_take(args, fl_value_new_custom_object(daemon_storage_storage_message_type_id, G_OBJECT(value)));
  g_autofree gchar* channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.StorageFlutterApi.changed%s", self->suffix);
  g_autoptr(DaemonStorageMessageCodec) codec = daemon_storage_message_codec_new();
  FlBasicMessageChannel* channel = fl_basic_message_channel_new(self->messenger, channel_name, FL_MESSAGE_CODEC(codec));
  GTask* task = g_task_new(self, cancellable, callback, user_data);
  g_task_set_task_data(task, channel, g_object_unref);
  fl_basic_message_channel_send(channel, args, cancellable, daemon_storage_storage_flutter_api_changed_cb, task);
}

DaemonStorageStorageFlutterApiChangedResponse* daemon_storage_storage_flutter_api_changed_finish(DaemonStorageStorageFlutterApi* self, GAsyncResult* result, GError** error) {
  g_autoptr(GTask) task = G_TASK(result);
  GAsyncResult* r = G_ASYNC_RESULT(g_task_propagate_pointer(task, nullptr));
  FlBasicMessageChannel* channel = FL_BASIC_MESSAGE_CHANNEL(g_task_get_task_data(task));
  g_autoptr(FlValue) response = fl_basic_message_channel_send_finish(channel, r, error);
  if (response == nullptr) {
    return nullptr;
  }
  return daemon_storage_storage_flutter_api_changed_response_new(response);
}
