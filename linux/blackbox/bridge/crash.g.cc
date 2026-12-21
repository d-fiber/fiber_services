#include <cmath>

#include <string.h>
#include "crash.g.h"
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

struct _BlackboxCrashMessageCodec {
  FlStandardMessageCodec parent_instance;
};

G_DEFINE_TYPE(BlackboxCrashMessageCodec, blackbox_crash_message_codec, fl_standard_message_codec_get_type())

static gboolean blackbox_crash_message_codec_write_value(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  if (fl_value_get_type(value) == FL_VALUE_TYPE_CUSTOM) {
    switch (fl_value_get_custom_type(value)) {
    }
  }

  return FL_STANDARD_MESSAGE_CODEC_CLASS(blackbox_crash_message_codec_parent_class)->write_value(codec, buffer, value, error);
}

static FlValue* blackbox_crash_message_codec_read_value_of_type(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, int type, GError** error) {
  switch (type) {
    default:
      return FL_STANDARD_MESSAGE_CODEC_CLASS(blackbox_crash_message_codec_parent_class)->read_value_of_type(codec, buffer, offset, type, error);
  }
}

static void blackbox_crash_message_codec_init(BlackboxCrashMessageCodec* self) {
}

static void blackbox_crash_message_codec_class_init(BlackboxCrashMessageCodecClass* klass) {
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->write_value = blackbox_crash_message_codec_write_value;
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->read_value_of_type = blackbox_crash_message_codec_read_value_of_type;
}

static BlackboxCrashMessageCodec* blackbox_crash_message_codec_new() {
  BlackboxCrashMessageCodec* self = BLACKBOX_CRASH_MESSAGE_CODEC(g_object_new(blackbox_crash_message_codec_get_type(), nullptr));
  return self;
}

struct _BlackboxCrashCrashHostApiTakePendingResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(BlackboxCrashCrashHostApiTakePendingResponse, blackbox_crash_crash_host_api_take_pending_response, G_TYPE_OBJECT)

static void blackbox_crash_crash_host_api_take_pending_response_dispose(GObject* object) {
  BlackboxCrashCrashHostApiTakePendingResponse* self = BLACKBOX_CRASH_CRASH_HOST_API_TAKE_PENDING_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(blackbox_crash_crash_host_api_take_pending_response_parent_class)->dispose(object);
}

static void blackbox_crash_crash_host_api_take_pending_response_init(BlackboxCrashCrashHostApiTakePendingResponse* self) {
}

static void blackbox_crash_crash_host_api_take_pending_response_class_init(BlackboxCrashCrashHostApiTakePendingResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = blackbox_crash_crash_host_api_take_pending_response_dispose;
}

BlackboxCrashCrashHostApiTakePendingResponse* blackbox_crash_crash_host_api_take_pending_response_new(const gchar* return_value) {
  BlackboxCrashCrashHostApiTakePendingResponse* self = BLACKBOX_CRASH_CRASH_HOST_API_TAKE_PENDING_RESPONSE(g_object_new(blackbox_crash_crash_host_api_take_pending_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_string(return_value) : fl_value_new_null());
  return self;
}

BlackboxCrashCrashHostApiTakePendingResponse* blackbox_crash_crash_host_api_take_pending_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  BlackboxCrashCrashHostApiTakePendingResponse* self = BLACKBOX_CRASH_CRASH_HOST_API_TAKE_PENDING_RESPONSE(g_object_new(blackbox_crash_crash_host_api_take_pending_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _BlackboxCrashCrashHostApiKeepContextResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(BlackboxCrashCrashHostApiKeepContextResponse, blackbox_crash_crash_host_api_keep_context_response, G_TYPE_OBJECT)

static void blackbox_crash_crash_host_api_keep_context_response_dispose(GObject* object) {
  BlackboxCrashCrashHostApiKeepContextResponse* self = BLACKBOX_CRASH_CRASH_HOST_API_KEEP_CONTEXT_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(blackbox_crash_crash_host_api_keep_context_response_parent_class)->dispose(object);
}

static void blackbox_crash_crash_host_api_keep_context_response_init(BlackboxCrashCrashHostApiKeepContextResponse* self) {
}

static void blackbox_crash_crash_host_api_keep_context_response_class_init(BlackboxCrashCrashHostApiKeepContextResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = blackbox_crash_crash_host_api_keep_context_response_dispose;
}

BlackboxCrashCrashHostApiKeepContextResponse* blackbox_crash_crash_host_api_keep_context_response_new() {
  BlackboxCrashCrashHostApiKeepContextResponse* self = BLACKBOX_CRASH_CRASH_HOST_API_KEEP_CONTEXT_RESPONSE(g_object_new(blackbox_crash_crash_host_api_keep_context_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_null());
  return self;
}

BlackboxCrashCrashHostApiKeepContextResponse* blackbox_crash_crash_host_api_keep_context_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  BlackboxCrashCrashHostApiKeepContextResponse* self = BLACKBOX_CRASH_CRASH_HOST_API_KEEP_CONTEXT_RESPONSE(g_object_new(blackbox_crash_crash_host_api_keep_context_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _BlackboxCrashCrashHostApi {
  GObject parent_instance;

  const BlackboxCrashCrashHostApiVTable* vtable;
  gpointer user_data;
  GDestroyNotify user_data_free_func;
};

G_DEFINE_TYPE(BlackboxCrashCrashHostApi, blackbox_crash_crash_host_api, G_TYPE_OBJECT)

static void blackbox_crash_crash_host_api_dispose(GObject* object) {
  BlackboxCrashCrashHostApi* self = BLACKBOX_CRASH_CRASH_HOST_API(object);
  if (self->user_data != nullptr) {
    self->user_data_free_func(self->user_data);
  }
  self->user_data = nullptr;
  G_OBJECT_CLASS(blackbox_crash_crash_host_api_parent_class)->dispose(object);
}

static void blackbox_crash_crash_host_api_init(BlackboxCrashCrashHostApi* self) {
}

static void blackbox_crash_crash_host_api_class_init(BlackboxCrashCrashHostApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = blackbox_crash_crash_host_api_dispose;
}

static BlackboxCrashCrashHostApi* blackbox_crash_crash_host_api_new(const BlackboxCrashCrashHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  BlackboxCrashCrashHostApi* self = BLACKBOX_CRASH_CRASH_HOST_API(g_object_new(blackbox_crash_crash_host_api_get_type(), nullptr));
  self->vtable = vtable;
  self->user_data = user_data;
  self->user_data_free_func = user_data_free_func;
  return self;
}

static void blackbox_crash_crash_host_api_take_pending_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  BlackboxCrashCrashHostApi* self = BLACKBOX_CRASH_CRASH_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->take_pending == nullptr) {
    return;
  }

  g_autoptr(BlackboxCrashCrashHostApiTakePendingResponse) response = self->vtable->take_pending(self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "CrashHostApi", "takePending");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "CrashHostApi", "takePending", error->message);
  }
}

static void blackbox_crash_crash_host_api_keep_context_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  BlackboxCrashCrashHostApi* self = BLACKBOX_CRASH_CRASH_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->keep_context == nullptr) {
    return;
  }

  FlValue* value0 = fl_value_get_list_value(message_, 0);
  const gchar* context = fl_value_get_string(value0);
  g_autoptr(BlackboxCrashCrashHostApiKeepContextResponse) response = self->vtable->keep_context(context, self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "CrashHostApi", "keepContext");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "CrashHostApi", "keepContext", error->message);
  }
}

void blackbox_crash_crash_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const BlackboxCrashCrashHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  g_autoptr(BlackboxCrashCrashHostApi) api_data = blackbox_crash_crash_host_api_new(vtable, user_data, user_data_free_func);

  g_autoptr(BlackboxCrashMessageCodec) codec = blackbox_crash_message_codec_new();
  g_autofree gchar* take_pending_channel_name = g_strdup_printf("dev.flutter.pigeon.blackbox.CrashHostApi.takePending%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) take_pending_channel = fl_basic_message_channel_new(messenger, take_pending_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(take_pending_channel, blackbox_crash_crash_host_api_take_pending_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* keep_context_channel_name = g_strdup_printf("dev.flutter.pigeon.blackbox.CrashHostApi.keepContext%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) keep_context_channel = fl_basic_message_channel_new(messenger, keep_context_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(keep_context_channel, blackbox_crash_crash_host_api_keep_context_cb, g_object_ref(api_data), g_object_unref);
}

void blackbox_crash_crash_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");

  g_autoptr(BlackboxCrashMessageCodec) codec = blackbox_crash_message_codec_new();
  g_autofree gchar* take_pending_channel_name = g_strdup_printf("dev.flutter.pigeon.blackbox.CrashHostApi.takePending%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) take_pending_channel = fl_basic_message_channel_new(messenger, take_pending_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(take_pending_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* keep_context_channel_name = g_strdup_printf("dev.flutter.pigeon.blackbox.CrashHostApi.keepContext%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) keep_context_channel = fl_basic_message_channel_new(messenger, keep_context_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(keep_context_channel, nullptr, nullptr, nullptr);
}
