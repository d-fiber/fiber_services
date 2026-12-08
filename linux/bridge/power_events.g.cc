#include <cmath>

#include <string.h>
#include "power_events.g.h"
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

struct _DaemonPowerEventsMessageCodec {
  FlStandardMessageCodec parent_instance;
};

G_DEFINE_TYPE(DaemonPowerEventsMessageCodec, daemon_power_events_message_codec, fl_standard_message_codec_get_type())

static gboolean daemon_power_events_message_codec_write_value(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  if (fl_value_get_type(value) == FL_VALUE_TYPE_CUSTOM) {
    switch (fl_value_get_custom_type(value)) {
    }
  }

  return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_power_events_message_codec_parent_class)->write_value(codec, buffer, value, error);
}

static FlValue* daemon_power_events_message_codec_read_value_of_type(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, int type, GError** error) {
  switch (type) {
    default:
      return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_power_events_message_codec_parent_class)->read_value_of_type(codec, buffer, offset, type, error);
  }
}

static void daemon_power_events_message_codec_init(DaemonPowerEventsMessageCodec* self) {
}

static void daemon_power_events_message_codec_class_init(DaemonPowerEventsMessageCodecClass* klass) {
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->write_value = daemon_power_events_message_codec_write_value;
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->read_value_of_type = daemon_power_events_message_codec_read_value_of_type;
}

static DaemonPowerEventsMessageCodec* daemon_power_events_message_codec_new() {
  DaemonPowerEventsMessageCodec* self = DAEMON_POWER_EVENTS_MESSAGE_CODEC(g_object_new(daemon_power_events_message_codec_get_type(), nullptr));
  return self;
}

struct _DaemonPowerEventsPowerEventsHostApiListenResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonPowerEventsPowerEventsHostApiListenResponse, daemon_power_events_power_events_host_api_listen_response, G_TYPE_OBJECT)

static void daemon_power_events_power_events_host_api_listen_response_dispose(GObject* object) {
  DaemonPowerEventsPowerEventsHostApiListenResponse* self = DAEMON_POWER_EVENTS_POWER_EVENTS_HOST_API_LISTEN_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_power_events_power_events_host_api_listen_response_parent_class)->dispose(object);
}

static void daemon_power_events_power_events_host_api_listen_response_init(DaemonPowerEventsPowerEventsHostApiListenResponse* self) {
}

static void daemon_power_events_power_events_host_api_listen_response_class_init(DaemonPowerEventsPowerEventsHostApiListenResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_power_events_power_events_host_api_listen_response_dispose;
}

DaemonPowerEventsPowerEventsHostApiListenResponse* daemon_power_events_power_events_host_api_listen_response_new() {
  DaemonPowerEventsPowerEventsHostApiListenResponse* self = DAEMON_POWER_EVENTS_POWER_EVENTS_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_power_events_power_events_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_null());
  return self;
}

DaemonPowerEventsPowerEventsHostApiListenResponse* daemon_power_events_power_events_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonPowerEventsPowerEventsHostApiListenResponse* self = DAEMON_POWER_EVENTS_POWER_EVENTS_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_power_events_power_events_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonPowerEventsPowerEventsHostApi {
  GObject parent_instance;

  const DaemonPowerEventsPowerEventsHostApiVTable* vtable;
  gpointer user_data;
  GDestroyNotify user_data_free_func;
};

G_DEFINE_TYPE(DaemonPowerEventsPowerEventsHostApi, daemon_power_events_power_events_host_api, G_TYPE_OBJECT)

static void daemon_power_events_power_events_host_api_dispose(GObject* object) {
  DaemonPowerEventsPowerEventsHostApi* self = DAEMON_POWER_EVENTS_POWER_EVENTS_HOST_API(object);
  if (self->user_data != nullptr) {
    self->user_data_free_func(self->user_data);
  }
  self->user_data = nullptr;
  G_OBJECT_CLASS(daemon_power_events_power_events_host_api_parent_class)->dispose(object);
}

static void daemon_power_events_power_events_host_api_init(DaemonPowerEventsPowerEventsHostApi* self) {
}

static void daemon_power_events_power_events_host_api_class_init(DaemonPowerEventsPowerEventsHostApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_power_events_power_events_host_api_dispose;
}

static DaemonPowerEventsPowerEventsHostApi* daemon_power_events_power_events_host_api_new(const DaemonPowerEventsPowerEventsHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  DaemonPowerEventsPowerEventsHostApi* self = DAEMON_POWER_EVENTS_POWER_EVENTS_HOST_API(g_object_new(daemon_power_events_power_events_host_api_get_type(), nullptr));
  self->vtable = vtable;
  self->user_data = user_data;
  self->user_data_free_func = user_data_free_func;
  return self;
}

static void daemon_power_events_power_events_host_api_listen_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonPowerEventsPowerEventsHostApi* self = DAEMON_POWER_EVENTS_POWER_EVENTS_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->listen == nullptr) {
    return;
  }

  FlValue* value0 = fl_value_get_list_value(message_, 0);
  gboolean is_listening = fl_value_get_bool(value0);
  g_autoptr(DaemonPowerEventsPowerEventsHostApiListenResponse) response = self->vtable->listen(is_listening, self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "PowerEventsHostApi", "listen");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "PowerEventsHostApi", "listen", error->message);
  }
}

void daemon_power_events_power_events_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonPowerEventsPowerEventsHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  g_autoptr(DaemonPowerEventsPowerEventsHostApi) api_data = daemon_power_events_power_events_host_api_new(vtable, user_data, user_data_free_func);

  g_autoptr(DaemonPowerEventsMessageCodec) codec = daemon_power_events_message_codec_new();
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.PowerEventsHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, daemon_power_events_power_events_host_api_listen_cb, g_object_ref(api_data), g_object_unref);
}

void daemon_power_events_power_events_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");

  g_autoptr(DaemonPowerEventsMessageCodec) codec = daemon_power_events_message_codec_new();
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.PowerEventsHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, nullptr, nullptr, nullptr);
}

struct _DaemonPowerEventsPowerEventsFlutterApi {
  GObject parent_instance;

  FlBinaryMessenger* messenger;
  gchar *suffix;
};

G_DEFINE_TYPE(DaemonPowerEventsPowerEventsFlutterApi, daemon_power_events_power_events_flutter_api, G_TYPE_OBJECT)

static void daemon_power_events_power_events_flutter_api_dispose(GObject* object) {
  DaemonPowerEventsPowerEventsFlutterApi* self = DAEMON_POWER_EVENTS_POWER_EVENTS_FLUTTER_API(object);
  g_clear_object(&self->messenger);
  g_clear_pointer(&self->suffix, g_free);
  G_OBJECT_CLASS(daemon_power_events_power_events_flutter_api_parent_class)->dispose(object);
}

static void daemon_power_events_power_events_flutter_api_init(DaemonPowerEventsPowerEventsFlutterApi* self) {
}

static void daemon_power_events_power_events_flutter_api_class_init(DaemonPowerEventsPowerEventsFlutterApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_power_events_power_events_flutter_api_dispose;
}

DaemonPowerEventsPowerEventsFlutterApi* daemon_power_events_power_events_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix) {
  DaemonPowerEventsPowerEventsFlutterApi* self = DAEMON_POWER_EVENTS_POWER_EVENTS_FLUTTER_API(g_object_new(daemon_power_events_power_events_flutter_api_get_type(), nullptr));
  self->messenger = FL_BINARY_MESSENGER(g_object_ref(messenger));
  self->suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  return self;
}

struct _DaemonPowerEventsPowerEventsFlutterApiWokeResponse {
  GObject parent_instance;

  FlValue* error;
};

G_DEFINE_TYPE(DaemonPowerEventsPowerEventsFlutterApiWokeResponse, daemon_power_events_power_events_flutter_api_woke_response, G_TYPE_OBJECT)

static void daemon_power_events_power_events_flutter_api_woke_response_dispose(GObject* object) {
  DaemonPowerEventsPowerEventsFlutterApiWokeResponse* self = DAEMON_POWER_EVENTS_POWER_EVENTS_FLUTTER_API_WOKE_RESPONSE(object);
  g_clear_pointer(&self->error, fl_value_unref);
  G_OBJECT_CLASS(daemon_power_events_power_events_flutter_api_woke_response_parent_class)->dispose(object);
}

static void daemon_power_events_power_events_flutter_api_woke_response_init(DaemonPowerEventsPowerEventsFlutterApiWokeResponse* self) {
}

static void daemon_power_events_power_events_flutter_api_woke_response_class_init(DaemonPowerEventsPowerEventsFlutterApiWokeResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_power_events_power_events_flutter_api_woke_response_dispose;
}

static DaemonPowerEventsPowerEventsFlutterApiWokeResponse* daemon_power_events_power_events_flutter_api_woke_response_new(FlValue* response) {
  DaemonPowerEventsPowerEventsFlutterApiWokeResponse* self = DAEMON_POWER_EVENTS_POWER_EVENTS_FLUTTER_API_WOKE_RESPONSE(g_object_new(daemon_power_events_power_events_flutter_api_woke_response_get_type(), nullptr));
  if (fl_value_get_length(response) > 1) {
    self->error = fl_value_ref(response);
  }
  return self;
}

gboolean daemon_power_events_power_events_flutter_api_woke_response_is_error(DaemonPowerEventsPowerEventsFlutterApiWokeResponse* self) {
  g_return_val_if_fail(DAEMON_POWER_EVENTS_IS_POWER_EVENTS_FLUTTER_API_WOKE_RESPONSE(self), FALSE);
  return self->error != nullptr;
}

const gchar* daemon_power_events_power_events_flutter_api_woke_response_get_error_code(DaemonPowerEventsPowerEventsFlutterApiWokeResponse* self) {
  g_return_val_if_fail(DAEMON_POWER_EVENTS_IS_POWER_EVENTS_FLUTTER_API_WOKE_RESPONSE(self), nullptr);
  g_assert(daemon_power_events_power_events_flutter_api_woke_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 0));
}

const gchar* daemon_power_events_power_events_flutter_api_woke_response_get_error_message(DaemonPowerEventsPowerEventsFlutterApiWokeResponse* self) {
  g_return_val_if_fail(DAEMON_POWER_EVENTS_IS_POWER_EVENTS_FLUTTER_API_WOKE_RESPONSE(self), nullptr);
  g_assert(daemon_power_events_power_events_flutter_api_woke_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 1));
}

FlValue* daemon_power_events_power_events_flutter_api_woke_response_get_error_details(DaemonPowerEventsPowerEventsFlutterApiWokeResponse* self) {
  g_return_val_if_fail(DAEMON_POWER_EVENTS_IS_POWER_EVENTS_FLUTTER_API_WOKE_RESPONSE(self), nullptr);
  g_assert(daemon_power_events_power_events_flutter_api_woke_response_is_error(self));
  return fl_value_get_list_value(self->error, 2);
}

static void daemon_power_events_power_events_flutter_api_woke_cb(GObject* object, GAsyncResult* result, gpointer user_data) {
  GTask* task = G_TASK(user_data);
  g_task_return_pointer(task, result, g_object_unref);
}

void daemon_power_events_power_events_flutter_api_woke(DaemonPowerEventsPowerEventsFlutterApi* self, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data) {
  g_autoptr(FlValue) args = fl_value_new_list();
  g_autofree gchar* channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.PowerEventsFlutterApi.woke%s", self->suffix);
  g_autoptr(DaemonPowerEventsMessageCodec) codec = daemon_power_events_message_codec_new();
  FlBasicMessageChannel* channel = fl_basic_message_channel_new(self->messenger, channel_name, FL_MESSAGE_CODEC(codec));
  GTask* task = g_task_new(self, cancellable, callback, user_data);
  g_task_set_task_data(task, channel, g_object_unref);
  fl_basic_message_channel_send(channel, args, cancellable, daemon_power_events_power_events_flutter_api_woke_cb, task);
}

DaemonPowerEventsPowerEventsFlutterApiWokeResponse* daemon_power_events_power_events_flutter_api_woke_finish(DaemonPowerEventsPowerEventsFlutterApi* self, GAsyncResult* result, GError** error) {
  g_autoptr(GTask) task = G_TASK(result);
  GAsyncResult* r = G_ASYNC_RESULT(g_task_propagate_pointer(task, nullptr));
  FlBasicMessageChannel* channel = FL_BASIC_MESSAGE_CHANNEL(g_task_get_task_data(task));
  g_autoptr(FlValue) response = fl_basic_message_channel_send_finish(channel, r, error);
  if (response == nullptr) {
    return nullptr;
  }
  return daemon_power_events_power_events_flutter_api_woke_response_new(response);
}
