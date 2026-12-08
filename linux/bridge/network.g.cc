#include <cmath>

#include <string.h>
#include "network.g.h"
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

struct _DaemonNetworkNetworkMessage {
  GObject parent_instance;

  DaemonNetworkNetworkKindMessage* kind;
  DaemonNetworkNetworkReachabilityMessage reachability;
  int64_t transports;
  gboolean is_metered;
  gboolean is_constrained;
  int64_t* link_downstream_kbps;
};

G_DEFINE_TYPE(DaemonNetworkNetworkMessage, daemon_network_network_message, G_TYPE_OBJECT)

static void daemon_network_network_message_dispose(GObject* object) {
  DaemonNetworkNetworkMessage* self = DAEMON_NETWORK_NETWORK_MESSAGE(object);
  g_clear_pointer(&self->kind, g_free);
  g_clear_pointer(&self->link_downstream_kbps, g_free);
  G_OBJECT_CLASS(daemon_network_network_message_parent_class)->dispose(object);
}

static void daemon_network_network_message_init(DaemonNetworkNetworkMessage* self) {
}

static void daemon_network_network_message_class_init(DaemonNetworkNetworkMessageClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_message_dispose;
}

DaemonNetworkNetworkMessage* daemon_network_network_message_new(DaemonNetworkNetworkKindMessage* kind, DaemonNetworkNetworkReachabilityMessage reachability, int64_t transports, gboolean is_metered, gboolean is_constrained, int64_t* link_downstream_kbps) {
  DaemonNetworkNetworkMessage* self = DAEMON_NETWORK_NETWORK_MESSAGE(g_object_new(daemon_network_network_message_get_type(), nullptr));
  if (kind != nullptr) {
    self->kind = static_cast<DaemonNetworkNetworkKindMessage*>(malloc(sizeof(DaemonNetworkNetworkKindMessage)));
    *self->kind = *kind;
  }
  else {
    self->kind = nullptr;
  }
  self->reachability = reachability;
  self->transports = transports;
  self->is_metered = is_metered;
  self->is_constrained = is_constrained;
  if (link_downstream_kbps != nullptr) {
    self->link_downstream_kbps = static_cast<int64_t*>(malloc(sizeof(int64_t)));
    *self->link_downstream_kbps = *link_downstream_kbps;
  }
  else {
    self->link_downstream_kbps = nullptr;
  }
  return self;
}

DaemonNetworkNetworkKindMessage* daemon_network_network_message_get_kind(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), nullptr);
  return self->kind;
}

DaemonNetworkNetworkReachabilityMessage daemon_network_network_message_get_reachability(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), static_cast<DaemonNetworkNetworkReachabilityMessage>(0));
  return self->reachability;
}

int64_t daemon_network_network_message_get_transports(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), 0);
  return self->transports;
}

gboolean daemon_network_network_message_get_is_metered(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), FALSE);
  return self->is_metered;
}

gboolean daemon_network_network_message_get_is_constrained(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), FALSE);
  return self->is_constrained;
}

int64_t* daemon_network_network_message_get_link_downstream_kbps(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), nullptr);
  return self->link_downstream_kbps;
}

static FlValue* daemon_network_network_message_to_list(DaemonNetworkNetworkMessage* self) {
  FlValue* values = fl_value_new_list();
  fl_value_append_take(values, self->kind != nullptr ? fl_value_new_custom(daemon_network_network_kind_message_type_id, fl_value_new_int(*self->kind), (GDestroyNotify)fl_value_unref) : fl_value_new_null());
  fl_value_append_take(values, fl_value_new_custom(daemon_network_network_reachability_message_type_id, fl_value_new_int(self->reachability), (GDestroyNotify)fl_value_unref));
  fl_value_append_take(values, fl_value_new_int(self->transports));
  fl_value_append_take(values, fl_value_new_bool(self->is_metered));
  fl_value_append_take(values, fl_value_new_bool(self->is_constrained));
  fl_value_append_take(values, self->link_downstream_kbps != nullptr ? fl_value_new_int(*self->link_downstream_kbps) : fl_value_new_null());
  return values;
}

static DaemonNetworkNetworkMessage* daemon_network_network_message_new_from_list(FlValue* values) {
  FlValue* value0 = fl_value_get_list_value(values, 0);
  DaemonNetworkNetworkKindMessage* kind = nullptr;
  DaemonNetworkNetworkKindMessage kind_value;
  if (fl_value_get_type(value0) != FL_VALUE_TYPE_NULL) {
    kind_value = static_cast<DaemonNetworkNetworkKindMessage>(fl_value_get_int(reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value0)))));
    kind = &kind_value;
  }
  FlValue* value1 = fl_value_get_list_value(values, 1);
  DaemonNetworkNetworkReachabilityMessage reachability = static_cast<DaemonNetworkNetworkReachabilityMessage>(fl_value_get_int(reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value1)))));
  FlValue* value2 = fl_value_get_list_value(values, 2);
  int64_t transports = fl_value_get_int(value2);
  FlValue* value3 = fl_value_get_list_value(values, 3);
  gboolean is_metered = fl_value_get_bool(value3);
  FlValue* value4 = fl_value_get_list_value(values, 4);
  gboolean is_constrained = fl_value_get_bool(value4);
  FlValue* value5 = fl_value_get_list_value(values, 5);
  int64_t* link_downstream_kbps = nullptr;
  int64_t link_downstream_kbps_value;
  if (fl_value_get_type(value5) != FL_VALUE_TYPE_NULL) {
    link_downstream_kbps_value = fl_value_get_int(value5);
    link_downstream_kbps = &link_downstream_kbps_value;
  }
  return daemon_network_network_message_new(kind, reachability, transports, is_metered, is_constrained, link_downstream_kbps);
}

gboolean daemon_network_network_message_equals(DaemonNetworkNetworkMessage* a, DaemonNetworkNetworkMessage* b) {
  if (a == b) {
    return TRUE;
  }
  if (a == nullptr || b == nullptr) {
    return FALSE;
  }
  if ((a->kind == nullptr) != (b->kind == nullptr)) {
    return FALSE;
  }
  if (a->kind != nullptr && *a->kind != *b->kind) {
    return FALSE;
  }
  if (a->reachability != b->reachability) {
    return FALSE;
  }
  if (a->transports != b->transports) {
    return FALSE;
  }
  if (a->is_metered != b->is_metered) {
    return FALSE;
  }
  if (a->is_constrained != b->is_constrained) {
    return FALSE;
  }
  if ((a->link_downstream_kbps == nullptr) != (b->link_downstream_kbps == nullptr)) {
    return FALSE;
  }
  if (a->link_downstream_kbps != nullptr && *a->link_downstream_kbps != *b->link_downstream_kbps) {
    return FALSE;
  }
  return TRUE;
}

guint daemon_network_network_message_hash(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), 0);
  guint result = 0;
  result = result * 31 + (self->kind != nullptr ? static_cast<guint>(*self->kind) : 0);
  result = result * 31 + static_cast<guint>(self->reachability);
  result = result * 31 + static_cast<guint>(self->transports);
  result = result * 31 + static_cast<guint>(self->is_metered);
  result = result * 31 + static_cast<guint>(self->is_constrained);
  result = result * 31 + (self->link_downstream_kbps != nullptr ? static_cast<guint>(*self->link_downstream_kbps) : 0);
  return result;
}

gchar* daemon_network_network_message_to_string(DaemonNetworkNetworkMessage* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_MESSAGE(self), NULL);
  GString* str = g_string_new("NetworkMessage(");
  g_string_append(str, "kind: ");
  if (self->kind != nullptr) {
    g_string_append_printf(str, "%d", static_cast<int>(*self->kind));
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ", reachability: ");
  g_string_append_printf(str, "%d", static_cast<int>(self->reachability));
  g_string_append(str, ", transports: ");
  g_string_append_printf(str, "%" G_GINT64_FORMAT, self->transports);
  g_string_append(str, ", is_metered: ");
  g_string_append(str, self->is_metered ? "true" : "false");
  g_string_append(str, ", is_constrained: ");
  g_string_append(str, self->is_constrained ? "true" : "false");
  g_string_append(str, ", link_downstream_kbps: ");
  if (self->link_downstream_kbps != nullptr) {
    g_string_append_printf(str, "%" G_GINT64_FORMAT, *self->link_downstream_kbps);
  }
  else {
    g_string_append(str, "null");
  }
  g_string_append(str, ")");
  return g_string_free(str, FALSE);
}

struct _DaemonNetworkMessageCodec {
  FlStandardMessageCodec parent_instance;
};

G_DEFINE_TYPE(DaemonNetworkMessageCodec, daemon_network_message_codec, fl_standard_message_codec_get_type())

const int daemon_network_network_kind_message_type_id = 129;
const int daemon_network_network_reachability_message_type_id = 130;
const int daemon_network_network_message_type_id = 131;

static gboolean daemon_network_message_codec_write_daemon_network_network_kind_message(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  uint8_t type = daemon_network_network_kind_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  return fl_standard_message_codec_write_value(codec, buffer, value, error);
}

static gboolean daemon_network_message_codec_write_daemon_network_network_reachability_message(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  uint8_t type = daemon_network_network_reachability_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  return fl_standard_message_codec_write_value(codec, buffer, value, error);
}

static gboolean daemon_network_message_codec_write_daemon_network_network_message(FlStandardMessageCodec* codec, GByteArray* buffer, DaemonNetworkNetworkMessage* value, GError** error) {
  uint8_t type = daemon_network_network_message_type_id;
  g_byte_array_append(buffer, &type, sizeof(uint8_t));
  g_autoptr(FlValue) values = daemon_network_network_message_to_list(value);
  return fl_standard_message_codec_write_value(codec, buffer, values, error);
}

static gboolean daemon_network_message_codec_write_value(FlStandardMessageCodec* codec, GByteArray* buffer, FlValue* value, GError** error) {
  if (fl_value_get_type(value) == FL_VALUE_TYPE_CUSTOM) {
    switch (fl_value_get_custom_type(value)) {
      case daemon_network_network_kind_message_type_id:
        return daemon_network_message_codec_write_daemon_network_network_kind_message(codec, buffer, reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value))), error);
      case daemon_network_network_reachability_message_type_id:
        return daemon_network_message_codec_write_daemon_network_network_reachability_message(codec, buffer, reinterpret_cast<FlValue*>(const_cast<gpointer>(fl_value_get_custom_value(value))), error);
      case daemon_network_network_message_type_id:
        return daemon_network_message_codec_write_daemon_network_network_message(codec, buffer, DAEMON_NETWORK_NETWORK_MESSAGE(fl_value_get_custom_value_object(value)), error);
    }
  }

  return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_network_message_codec_parent_class)->write_value(codec, buffer, value, error);
}

static FlValue* daemon_network_message_codec_read_daemon_network_network_kind_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  return fl_value_new_custom(daemon_network_network_kind_message_type_id, fl_standard_message_codec_read_value(codec, buffer, offset, error), (GDestroyNotify)fl_value_unref);
}

static FlValue* daemon_network_message_codec_read_daemon_network_network_reachability_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  return fl_value_new_custom(daemon_network_network_reachability_message_type_id, fl_standard_message_codec_read_value(codec, buffer, offset, error), (GDestroyNotify)fl_value_unref);
}

static FlValue* daemon_network_message_codec_read_daemon_network_network_message(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, GError** error) {
  g_autoptr(FlValue) values = fl_standard_message_codec_read_value(codec, buffer, offset, error);
  if (values == nullptr) {
    return nullptr;
  }

  g_autoptr(DaemonNetworkNetworkMessage) value = daemon_network_network_message_new_from_list(values);
  if (value == nullptr) {
    g_set_error(error, FL_MESSAGE_CODEC_ERROR, FL_MESSAGE_CODEC_ERROR_FAILED, "Invalid data received for MessageData");
    return nullptr;
  }

  return fl_value_new_custom_object(daemon_network_network_message_type_id, G_OBJECT(value));
}

static FlValue* daemon_network_message_codec_read_value_of_type(FlStandardMessageCodec* codec, GBytes* buffer, size_t* offset, int type, GError** error) {
  switch (type) {
    case daemon_network_network_kind_message_type_id:
      return daemon_network_message_codec_read_daemon_network_network_kind_message(codec, buffer, offset, error);
    case daemon_network_network_reachability_message_type_id:
      return daemon_network_message_codec_read_daemon_network_network_reachability_message(codec, buffer, offset, error);
    case daemon_network_network_message_type_id:
      return daemon_network_message_codec_read_daemon_network_network_message(codec, buffer, offset, error);
    default:
      return FL_STANDARD_MESSAGE_CODEC_CLASS(daemon_network_message_codec_parent_class)->read_value_of_type(codec, buffer, offset, type, error);
  }
}

static void daemon_network_message_codec_init(DaemonNetworkMessageCodec* self) {
}

static void daemon_network_message_codec_class_init(DaemonNetworkMessageCodecClass* klass) {
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->write_value = daemon_network_message_codec_write_value;
  FL_STANDARD_MESSAGE_CODEC_CLASS(klass)->read_value_of_type = daemon_network_message_codec_read_value_of_type;
}

static DaemonNetworkMessageCodec* daemon_network_message_codec_new() {
  DaemonNetworkMessageCodec* self = DAEMON_NETWORK_MESSAGE_CODEC(g_object_new(daemon_network_message_codec_get_type(), nullptr));
  return self;
}

struct _DaemonNetworkNetworkHostApiResponseHandle {
  GObject parent_instance;

  FlBasicMessageChannel* channel;
  FlBasicMessageChannelResponseHandle* response_handle;
};

G_DEFINE_TYPE(DaemonNetworkNetworkHostApiResponseHandle, daemon_network_network_host_api_response_handle, G_TYPE_OBJECT)

static void daemon_network_network_host_api_response_handle_dispose(GObject* object) {
  DaemonNetworkNetworkHostApiResponseHandle* self = DAEMON_NETWORK_NETWORK_HOST_API_RESPONSE_HANDLE(object);
  g_clear_object(&self->channel);
  g_clear_object(&self->response_handle);
  G_OBJECT_CLASS(daemon_network_network_host_api_response_handle_parent_class)->dispose(object);
}

static void daemon_network_network_host_api_response_handle_init(DaemonNetworkNetworkHostApiResponseHandle* self) {
}

static void daemon_network_network_host_api_response_handle_class_init(DaemonNetworkNetworkHostApiResponseHandleClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_host_api_response_handle_dispose;
}

static DaemonNetworkNetworkHostApiResponseHandle* daemon_network_network_host_api_response_handle_new(FlBasicMessageChannel* channel, FlBasicMessageChannelResponseHandle* response_handle) {
  DaemonNetworkNetworkHostApiResponseHandle* self = DAEMON_NETWORK_NETWORK_HOST_API_RESPONSE_HANDLE(g_object_new(daemon_network_network_host_api_response_handle_get_type(), nullptr));
  self->channel = FL_BASIC_MESSAGE_CHANNEL(g_object_ref(channel));
  self->response_handle = FL_BASIC_MESSAGE_CHANNEL_RESPONSE_HANDLE(g_object_ref(response_handle));
  return self;
}

struct _DaemonNetworkNetworkHostApiReadResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonNetworkNetworkHostApiReadResponse, daemon_network_network_host_api_read_response, G_TYPE_OBJECT)

static void daemon_network_network_host_api_read_response_dispose(GObject* object) {
  DaemonNetworkNetworkHostApiReadResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_READ_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_network_network_host_api_read_response_parent_class)->dispose(object);
}

static void daemon_network_network_host_api_read_response_init(DaemonNetworkNetworkHostApiReadResponse* self) {
}

static void daemon_network_network_host_api_read_response_class_init(DaemonNetworkNetworkHostApiReadResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_host_api_read_response_dispose;
}

DaemonNetworkNetworkHostApiReadResponse* daemon_network_network_host_api_read_response_new(DaemonNetworkNetworkMessage* return_value) {
  DaemonNetworkNetworkHostApiReadResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_READ_RESPONSE(g_object_new(daemon_network_network_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_custom_object(daemon_network_network_message_type_id, G_OBJECT(return_value)));
  return self;
}

DaemonNetworkNetworkHostApiReadResponse* daemon_network_network_host_api_read_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonNetworkNetworkHostApiReadResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_READ_RESPONSE(g_object_new(daemon_network_network_host_api_read_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonNetworkNetworkHostApiListenResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonNetworkNetworkHostApiListenResponse, daemon_network_network_host_api_listen_response, G_TYPE_OBJECT)

static void daemon_network_network_host_api_listen_response_dispose(GObject* object) {
  DaemonNetworkNetworkHostApiListenResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_LISTEN_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_network_network_host_api_listen_response_parent_class)->dispose(object);
}

static void daemon_network_network_host_api_listen_response_init(DaemonNetworkNetworkHostApiListenResponse* self) {
}

static void daemon_network_network_host_api_listen_response_class_init(DaemonNetworkNetworkHostApiListenResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_host_api_listen_response_dispose;
}

DaemonNetworkNetworkHostApiListenResponse* daemon_network_network_host_api_listen_response_new(DaemonNetworkNetworkMessage* return_value) {
  DaemonNetworkNetworkHostApiListenResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_network_network_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, return_value != nullptr ? fl_value_new_custom_object(daemon_network_network_message_type_id, G_OBJECT(return_value)) : fl_value_new_null());
  return self;
}

DaemonNetworkNetworkHostApiListenResponse* daemon_network_network_host_api_listen_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonNetworkNetworkHostApiListenResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_LISTEN_RESPONSE(g_object_new(daemon_network_network_host_api_listen_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonNetworkNetworkHostApiSetProbeUrlResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonNetworkNetworkHostApiSetProbeUrlResponse, daemon_network_network_host_api_set_probe_url_response, G_TYPE_OBJECT)

static void daemon_network_network_host_api_set_probe_url_response_dispose(GObject* object) {
  DaemonNetworkNetworkHostApiSetProbeUrlResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_SET_PROBE_URL_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_network_network_host_api_set_probe_url_response_parent_class)->dispose(object);
}

static void daemon_network_network_host_api_set_probe_url_response_init(DaemonNetworkNetworkHostApiSetProbeUrlResponse* self) {
}

static void daemon_network_network_host_api_set_probe_url_response_class_init(DaemonNetworkNetworkHostApiSetProbeUrlResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_host_api_set_probe_url_response_dispose;
}

DaemonNetworkNetworkHostApiSetProbeUrlResponse* daemon_network_network_host_api_set_probe_url_response_new() {
  DaemonNetworkNetworkHostApiSetProbeUrlResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_SET_PROBE_URL_RESPONSE(g_object_new(daemon_network_network_host_api_set_probe_url_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_null());
  return self;
}

DaemonNetworkNetworkHostApiSetProbeUrlResponse* daemon_network_network_host_api_set_probe_url_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonNetworkNetworkHostApiSetProbeUrlResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_SET_PROBE_URL_RESPONSE(g_object_new(daemon_network_network_host_api_set_probe_url_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

G_DECLARE_FINAL_TYPE(DaemonNetworkNetworkHostApiRevalidateResponse, daemon_network_network_host_api_revalidate_response, DAEMON_NETWORK, NETWORK_HOST_API_REVALIDATE_RESPONSE, GObject)

struct _DaemonNetworkNetworkHostApiRevalidateResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonNetworkNetworkHostApiRevalidateResponse, daemon_network_network_host_api_revalidate_response, G_TYPE_OBJECT)

static void daemon_network_network_host_api_revalidate_response_dispose(GObject* object) {
  DaemonNetworkNetworkHostApiRevalidateResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_REVALIDATE_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_network_network_host_api_revalidate_response_parent_class)->dispose(object);
}

static void daemon_network_network_host_api_revalidate_response_init(DaemonNetworkNetworkHostApiRevalidateResponse* self) {
}

static void daemon_network_network_host_api_revalidate_response_class_init(DaemonNetworkNetworkHostApiRevalidateResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_host_api_revalidate_response_dispose;
}

static DaemonNetworkNetworkHostApiRevalidateResponse* daemon_network_network_host_api_revalidate_response_new(DaemonNetworkNetworkMessage* return_value) {
  DaemonNetworkNetworkHostApiRevalidateResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_REVALIDATE_RESPONSE(g_object_new(daemon_network_network_host_api_revalidate_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_custom_object(daemon_network_network_message_type_id, G_OBJECT(return_value)));
  return self;
}

static DaemonNetworkNetworkHostApiRevalidateResponse* daemon_network_network_host_api_revalidate_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonNetworkNetworkHostApiRevalidateResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_REVALIDATE_RESPONSE(g_object_new(daemon_network_network_host_api_revalidate_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonNetworkNetworkHostApiConfirmResponse {
  GObject parent_instance;

  FlValue* value;
};

G_DEFINE_TYPE(DaemonNetworkNetworkHostApiConfirmResponse, daemon_network_network_host_api_confirm_response, G_TYPE_OBJECT)

static void daemon_network_network_host_api_confirm_response_dispose(GObject* object) {
  DaemonNetworkNetworkHostApiConfirmResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_CONFIRM_RESPONSE(object);
  g_clear_pointer(&self->value, fl_value_unref);
  G_OBJECT_CLASS(daemon_network_network_host_api_confirm_response_parent_class)->dispose(object);
}

static void daemon_network_network_host_api_confirm_response_init(DaemonNetworkNetworkHostApiConfirmResponse* self) {
}

static void daemon_network_network_host_api_confirm_response_class_init(DaemonNetworkNetworkHostApiConfirmResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_host_api_confirm_response_dispose;
}

DaemonNetworkNetworkHostApiConfirmResponse* daemon_network_network_host_api_confirm_response_new() {
  DaemonNetworkNetworkHostApiConfirmResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_CONFIRM_RESPONSE(g_object_new(daemon_network_network_host_api_confirm_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_null());
  return self;
}

DaemonNetworkNetworkHostApiConfirmResponse* daemon_network_network_host_api_confirm_response_new_error(const gchar* code, const gchar* message, FlValue* details) {
  DaemonNetworkNetworkHostApiConfirmResponse* self = DAEMON_NETWORK_NETWORK_HOST_API_CONFIRM_RESPONSE(g_object_new(daemon_network_network_host_api_confirm_response_get_type(), nullptr));
  self->value = fl_value_new_list();
  fl_value_append_take(self->value, fl_value_new_string(code));
  fl_value_append_take(self->value, fl_value_new_string(message != nullptr ? message : ""));
  fl_value_append_take(self->value, details != nullptr ? fl_value_ref(details) : fl_value_new_null());
  return self;
}

struct _DaemonNetworkNetworkHostApi {
  GObject parent_instance;

  const DaemonNetworkNetworkHostApiVTable* vtable;
  gpointer user_data;
  GDestroyNotify user_data_free_func;
};

G_DEFINE_TYPE(DaemonNetworkNetworkHostApi, daemon_network_network_host_api, G_TYPE_OBJECT)

static void daemon_network_network_host_api_dispose(GObject* object) {
  DaemonNetworkNetworkHostApi* self = DAEMON_NETWORK_NETWORK_HOST_API(object);
  if (self->user_data != nullptr) {
    self->user_data_free_func(self->user_data);
  }
  self->user_data = nullptr;
  G_OBJECT_CLASS(daemon_network_network_host_api_parent_class)->dispose(object);
}

static void daemon_network_network_host_api_init(DaemonNetworkNetworkHostApi* self) {
}

static void daemon_network_network_host_api_class_init(DaemonNetworkNetworkHostApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_host_api_dispose;
}

static DaemonNetworkNetworkHostApi* daemon_network_network_host_api_new(const DaemonNetworkNetworkHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  DaemonNetworkNetworkHostApi* self = DAEMON_NETWORK_NETWORK_HOST_API(g_object_new(daemon_network_network_host_api_get_type(), nullptr));
  self->vtable = vtable;
  self->user_data = user_data;
  self->user_data_free_func = user_data_free_func;
  return self;
}

static void daemon_network_network_host_api_read_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonNetworkNetworkHostApi* self = DAEMON_NETWORK_NETWORK_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->read == nullptr) {
    return;
  }

  g_autoptr(DaemonNetworkNetworkHostApiReadResponse) response = self->vtable->read(self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "NetworkHostApi", "read");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "NetworkHostApi", "read", error->message);
  }
}

static void daemon_network_network_host_api_listen_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonNetworkNetworkHostApi* self = DAEMON_NETWORK_NETWORK_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->listen == nullptr) {
    return;
  }

  FlValue* value0 = fl_value_get_list_value(message_, 0);
  gboolean is_listening = fl_value_get_bool(value0);
  g_autoptr(DaemonNetworkNetworkHostApiListenResponse) response = self->vtable->listen(is_listening, self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "NetworkHostApi", "listen");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "NetworkHostApi", "listen", error->message);
  }
}

static void daemon_network_network_host_api_set_probe_url_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonNetworkNetworkHostApi* self = DAEMON_NETWORK_NETWORK_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->set_probe_url == nullptr) {
    return;
  }

  FlValue* value0 = fl_value_get_list_value(message_, 0);
  const gchar* url = fl_value_get_string(value0);
  g_autoptr(DaemonNetworkNetworkHostApiSetProbeUrlResponse) response = self->vtable->set_probe_url(url, self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "NetworkHostApi", "setProbeUrl");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "NetworkHostApi", "setProbeUrl", error->message);
  }
}

static void daemon_network_network_host_api_revalidate_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonNetworkNetworkHostApi* self = DAEMON_NETWORK_NETWORK_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->revalidate == nullptr) {
    return;
  }

  g_autoptr(DaemonNetworkNetworkHostApiResponseHandle) handle = daemon_network_network_host_api_response_handle_new(channel, response_handle);
  self->vtable->revalidate(handle, self->user_data);
}

static void daemon_network_network_host_api_confirm_cb(FlBasicMessageChannel* channel, FlValue* message_, FlBasicMessageChannelResponseHandle* response_handle, gpointer user_data) {
  DaemonNetworkNetworkHostApi* self = DAEMON_NETWORK_NETWORK_HOST_API(user_data);

  if (self->vtable == nullptr || self->vtable->confirm == nullptr) {
    return;
  }

  g_autoptr(DaemonNetworkNetworkHostApiConfirmResponse) response = self->vtable->confirm(self->user_data);
  if (response == nullptr) {
    g_warning("No response returned to %s.%s", "NetworkHostApi", "confirm");
    return;
  }

  g_autoptr(GError) error = NULL;
  if (!fl_basic_message_channel_respond(channel, response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "NetworkHostApi", "confirm", error->message);
  }
}

void daemon_network_network_host_api_set_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix, const DaemonNetworkNetworkHostApiVTable* vtable, gpointer user_data, GDestroyNotify user_data_free_func) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  g_autoptr(DaemonNetworkNetworkHostApi) api_data = daemon_network_network_host_api_new(vtable, user_data, user_data_free_func);

  g_autoptr(DaemonNetworkMessageCodec) codec = daemon_network_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, daemon_network_network_host_api_read_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, daemon_network_network_host_api_listen_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* set_probe_url_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.setProbeUrl%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) set_probe_url_channel = fl_basic_message_channel_new(messenger, set_probe_url_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(set_probe_url_channel, daemon_network_network_host_api_set_probe_url_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* revalidate_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.revalidate%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) revalidate_channel = fl_basic_message_channel_new(messenger, revalidate_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(revalidate_channel, daemon_network_network_host_api_revalidate_cb, g_object_ref(api_data), g_object_unref);
  g_autofree gchar* confirm_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.confirm%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) confirm_channel = fl_basic_message_channel_new(messenger, confirm_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(confirm_channel, daemon_network_network_host_api_confirm_cb, g_object_ref(api_data), g_object_unref);
}

void daemon_network_network_host_api_clear_method_handlers(FlBinaryMessenger* messenger, const gchar* suffix) {
  g_autofree gchar* dot_suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");

  g_autoptr(DaemonNetworkMessageCodec) codec = daemon_network_message_codec_new();
  g_autofree gchar* read_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.read%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) read_channel = fl_basic_message_channel_new(messenger, read_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(read_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* listen_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.listen%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) listen_channel = fl_basic_message_channel_new(messenger, listen_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(listen_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* set_probe_url_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.setProbeUrl%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) set_probe_url_channel = fl_basic_message_channel_new(messenger, set_probe_url_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(set_probe_url_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* revalidate_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.revalidate%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) revalidate_channel = fl_basic_message_channel_new(messenger, revalidate_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(revalidate_channel, nullptr, nullptr, nullptr);
  g_autofree gchar* confirm_channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkHostApi.confirm%s", dot_suffix);
  g_autoptr(FlBasicMessageChannel) confirm_channel = fl_basic_message_channel_new(messenger, confirm_channel_name, FL_MESSAGE_CODEC(codec));
  fl_basic_message_channel_set_message_handler(confirm_channel, nullptr, nullptr, nullptr);
}

void daemon_network_network_host_api_respond_revalidate(DaemonNetworkNetworkHostApiResponseHandle* response_handle, DaemonNetworkNetworkMessage* return_value) {
  g_autoptr(DaemonNetworkNetworkHostApiRevalidateResponse) response = daemon_network_network_host_api_revalidate_response_new(return_value);
  g_autoptr(GError) error = nullptr;
  if (!fl_basic_message_channel_respond(response_handle->channel, response_handle->response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "NetworkHostApi", "revalidate", error->message);
  }
}

void daemon_network_network_host_api_respond_error_revalidate(DaemonNetworkNetworkHostApiResponseHandle* response_handle, const gchar* code, const gchar* message, FlValue* details) {
  g_autoptr(DaemonNetworkNetworkHostApiRevalidateResponse) response = daemon_network_network_host_api_revalidate_response_new_error(code, message, details);
  g_autoptr(GError) error = nullptr;
  if (!fl_basic_message_channel_respond(response_handle->channel, response_handle->response_handle, response->value, &error)) {
    g_warning("Failed to send response to %s.%s: %s", "NetworkHostApi", "revalidate", error->message);
  }
}

struct _DaemonNetworkNetworkFlutterApi {
  GObject parent_instance;

  FlBinaryMessenger* messenger;
  gchar *suffix;
};

G_DEFINE_TYPE(DaemonNetworkNetworkFlutterApi, daemon_network_network_flutter_api, G_TYPE_OBJECT)

static void daemon_network_network_flutter_api_dispose(GObject* object) {
  DaemonNetworkNetworkFlutterApi* self = DAEMON_NETWORK_NETWORK_FLUTTER_API(object);
  g_clear_object(&self->messenger);
  g_clear_pointer(&self->suffix, g_free);
  G_OBJECT_CLASS(daemon_network_network_flutter_api_parent_class)->dispose(object);
}

static void daemon_network_network_flutter_api_init(DaemonNetworkNetworkFlutterApi* self) {
}

static void daemon_network_network_flutter_api_class_init(DaemonNetworkNetworkFlutterApiClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_flutter_api_dispose;
}

DaemonNetworkNetworkFlutterApi* daemon_network_network_flutter_api_new(FlBinaryMessenger* messenger, const gchar* suffix) {
  DaemonNetworkNetworkFlutterApi* self = DAEMON_NETWORK_NETWORK_FLUTTER_API(g_object_new(daemon_network_network_flutter_api_get_type(), nullptr));
  self->messenger = FL_BINARY_MESSENGER(g_object_ref(messenger));
  self->suffix = suffix != nullptr ? g_strdup_printf(".%s", suffix) : g_strdup("");
  return self;
}

struct _DaemonNetworkNetworkFlutterApiChangedResponse {
  GObject parent_instance;

  FlValue* error;
};

G_DEFINE_TYPE(DaemonNetworkNetworkFlutterApiChangedResponse, daemon_network_network_flutter_api_changed_response, G_TYPE_OBJECT)

static void daemon_network_network_flutter_api_changed_response_dispose(GObject* object) {
  DaemonNetworkNetworkFlutterApiChangedResponse* self = DAEMON_NETWORK_NETWORK_FLUTTER_API_CHANGED_RESPONSE(object);
  g_clear_pointer(&self->error, fl_value_unref);
  G_OBJECT_CLASS(daemon_network_network_flutter_api_changed_response_parent_class)->dispose(object);
}

static void daemon_network_network_flutter_api_changed_response_init(DaemonNetworkNetworkFlutterApiChangedResponse* self) {
}

static void daemon_network_network_flutter_api_changed_response_class_init(DaemonNetworkNetworkFlutterApiChangedResponseClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_network_flutter_api_changed_response_dispose;
}

static DaemonNetworkNetworkFlutterApiChangedResponse* daemon_network_network_flutter_api_changed_response_new(FlValue* response) {
  DaemonNetworkNetworkFlutterApiChangedResponse* self = DAEMON_NETWORK_NETWORK_FLUTTER_API_CHANGED_RESPONSE(g_object_new(daemon_network_network_flutter_api_changed_response_get_type(), nullptr));
  if (fl_value_get_length(response) > 1) {
    self->error = fl_value_ref(response);
  }
  return self;
}

gboolean daemon_network_network_flutter_api_changed_response_is_error(DaemonNetworkNetworkFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_FLUTTER_API_CHANGED_RESPONSE(self), FALSE);
  return self->error != nullptr;
}

const gchar* daemon_network_network_flutter_api_changed_response_get_error_code(DaemonNetworkNetworkFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_network_network_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 0));
}

const gchar* daemon_network_network_flutter_api_changed_response_get_error_message(DaemonNetworkNetworkFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_network_network_flutter_api_changed_response_is_error(self));
  return fl_value_get_string(fl_value_get_list_value(self->error, 1));
}

FlValue* daemon_network_network_flutter_api_changed_response_get_error_details(DaemonNetworkNetworkFlutterApiChangedResponse* self) {
  g_return_val_if_fail(DAEMON_NETWORK_IS_NETWORK_FLUTTER_API_CHANGED_RESPONSE(self), nullptr);
  g_assert(daemon_network_network_flutter_api_changed_response_is_error(self));
  return fl_value_get_list_value(self->error, 2);
}

static void daemon_network_network_flutter_api_changed_cb(GObject* object, GAsyncResult* result, gpointer user_data) {
  GTask* task = G_TASK(user_data);
  g_task_return_pointer(task, result, g_object_unref);
}

void daemon_network_network_flutter_api_changed(DaemonNetworkNetworkFlutterApi* self, DaemonNetworkNetworkMessage* value, GCancellable* cancellable, GAsyncReadyCallback callback, gpointer user_data) {
  g_autoptr(FlValue) args = fl_value_new_list();
  fl_value_append_take(args, fl_value_new_custom_object(daemon_network_network_message_type_id, G_OBJECT(value)));
  g_autofree gchar* channel_name = g_strdup_printf("dev.flutter.pigeon.daemon.NetworkFlutterApi.changed%s", self->suffix);
  g_autoptr(DaemonNetworkMessageCodec) codec = daemon_network_message_codec_new();
  FlBasicMessageChannel* channel = fl_basic_message_channel_new(self->messenger, channel_name, FL_MESSAGE_CODEC(codec));
  GTask* task = g_task_new(self, cancellable, callback, user_data);
  g_task_set_task_data(task, channel, g_object_unref);
  fl_basic_message_channel_send(channel, args, cancellable, daemon_network_network_flutter_api_changed_cb, task);
}

DaemonNetworkNetworkFlutterApiChangedResponse* daemon_network_network_flutter_api_changed_finish(DaemonNetworkNetworkFlutterApi* self, GAsyncResult* result, GError** error) {
  g_autoptr(GTask) task = G_TASK(result);
  GAsyncResult* r = G_ASYNC_RESULT(g_task_propagate_pointer(task, nullptr));
  FlBasicMessageChannel* channel = FL_BASIC_MESSAGE_CHANNEL(g_task_get_task_data(task));
  g_autoptr(FlValue) response = fl_basic_message_channel_send_finish(channel, r, error);
  if (response == nullptr) {
    return nullptr;
  }
  return daemon_network_network_flutter_api_changed_response_new(response);
}
