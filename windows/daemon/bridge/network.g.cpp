#undef _HAS_EXCEPTIONS

#include "network.g.h"

#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <cmath>
#include <limits>
#include <map>
#include <optional>
#include <sstream>
#include <string>

namespace daemon_network {
using ::flutter::BasicMessageChannel;
using ::flutter::CustomEncodableValue;
using ::flutter::EncodableList;
using ::flutter::EncodableMap;
using ::flutter::EncodableValue;

FlutterError CreateConnectionError(const std::string channel_name) {
  return FlutterError(
      "channel-error",
      "Unable to establish connection on channel: '" + channel_name + "'.",
      EncodableValue(""));
}

namespace {
template<typename T>
bool PigeonInternalDeepEquals(const T& a, const T& b);

bool PigeonInternalDeepEquals(const double& a, const double& b);

template<typename T>
bool PigeonInternalDeepEquals(const std::vector<T>& a, const std::vector<T>& b);

template<typename K, typename V>
bool PigeonInternalDeepEquals(const std::map<K, V>& a, const std::map<K, V>& b);

template<typename T>
bool PigeonInternalDeepEquals(const std::optional<T>& a, const std::optional<T>& b);

template<typename T>
bool PigeonInternalDeepEquals(const std::unique_ptr<T>& a, const std::unique_ptr<T>& b);

bool PigeonInternalDeepEquals(const ::flutter::EncodableValue& a, const ::flutter::EncodableValue& b);

template<typename T>
bool PigeonInternalDeepEquals(const T& a, const T& b) {
  return a == b;
}

template<typename T>
bool PigeonInternalDeepEquals(const std::vector<T>& a, const std::vector<T>& b) {
  if (a.size() != b.size()) {
    return false;
  }
  for (size_t i = 0; i < a.size(); ++i) {
    if (!PigeonInternalDeepEquals(a[i], b[i])) {
      return false;
    }
  }
  return true;
}

template <typename K, typename V>
bool PigeonInternalDeepEquals(const std::map<K, V>& a, const std::map<K, V>& b) {
  if (a.size() != b.size()) {
    return false;
  }
  for (const auto& kv : a) {
    bool found = false;
    for (const auto& b_kv : b) {
      if (PigeonInternalDeepEquals(kv.first, b_kv.first)) {
        if (PigeonInternalDeepEquals(kv.second, b_kv.second)) {
          found = true;
          break;
        } else {
          return false;
        }
      }
    }
    if (!found) {
      return false;
    }
  }
  return true;
}

bool PigeonInternalDeepEquals(const double& a, const double& b) {
  return (a == b) || (std::isnan(a) && std::isnan(b));
}

template<typename T>
bool PigeonInternalDeepEquals(const std::optional<T>& a, const std::optional<T>& b) {
  if (!a && !b) {
    return true;
  }
  if (!a || !b) {
    return false;
  }
  return PigeonInternalDeepEquals(*a, *b);
}

template<typename T>
bool PigeonInternalDeepEquals(const std::unique_ptr<T>& a, const std::unique_ptr<T>& b) {
  if (a.get() == b.get()) {
    return true;
  }
  if (!a || !b) {
    return false;
  }
  return PigeonInternalDeepEquals(*a, *b);
}

bool PigeonInternalDeepEquals(const ::flutter::EncodableValue& a, const ::flutter::EncodableValue& b) {
  if (a.index() != b.index()) {
    return false;
  }
  if (const double* da = std::get_if<double>(&a)) {
    return PigeonInternalDeepEquals(*da, std::get<double>(b));
  } else if (const ::flutter::EncodableList* la = std::get_if<::flutter::EncodableList>(&a)) {
    return PigeonInternalDeepEquals(*la, std::get<::flutter::EncodableList>(b));
  } else if (const ::flutter::EncodableMap* ma = std::get_if<::flutter::EncodableMap>(&a)) {
    return PigeonInternalDeepEquals(*ma, std::get<::flutter::EncodableMap>(b));
  }
  return a == b;
}

template <typename T>
size_t PigeonInternalDeepHash(const T& v);

size_t PigeonInternalDeepHash(const double& v);

template <typename T>
size_t PigeonInternalDeepHash(const std::vector<T>& v);

template <typename K, typename V>
size_t PigeonInternalDeepHash(const std::map<K, V>& v);

template <typename T>
size_t PigeonInternalDeepHash(const std::optional<T>& v);

template <typename T>
size_t PigeonInternalDeepHash(const std::unique_ptr<T>& v);

size_t PigeonInternalDeepHash(const ::flutter::EncodableValue& v);

template <typename T>
size_t PigeonInternalDeepHash(const T& v) {
  return std::hash<T>()(v);
}

template <typename T>
size_t PigeonInternalDeepHash(const std::vector<T>& v) {
  size_t result = 1;
  for (const auto& item : v) {
    result = result * 31 + PigeonInternalDeepHash(item);
  }
  return result;
}

template <typename K, typename V>
size_t PigeonInternalDeepHash(const std::map<K, V>& v) {
  size_t result = 0;
  for (const auto& kv : v) {
    result += ((PigeonInternalDeepHash(kv.first) * 31) ^ PigeonInternalDeepHash(kv.second));
  }
  return result;
}

size_t PigeonInternalDeepHash(const double& v) {
  if (std::isnan(v)) {
    return std::hash<double>()(std::numeric_limits<double>::quiet_NaN());
  }
  if (v == 0.0) {
    return std::hash<double>()(0.0);
  }
  return std::hash<double>()(v);
}

template <typename T>
size_t PigeonInternalDeepHash(const std::optional<T>& v) {
  return v ? PigeonInternalDeepHash(*v) : 0;
}

template <typename T>
size_t PigeonInternalDeepHash(const std::unique_ptr<T>& v) {
  return v ? PigeonInternalDeepHash(*v) : 0;
}

size_t PigeonInternalDeepHash(const ::flutter::EncodableValue& v) {
  size_t result = v.index();
  if (const double* dv = std::get_if<double>(&v)) {
    result = result * 31 + PigeonInternalDeepHash(*dv);
  } else if (const ::flutter::EncodableList* lv =
                 std::get_if<::flutter::EncodableList>(&v)) {
    result = result * 31 + PigeonInternalDeepHash(*lv);
  } else if (const ::flutter::EncodableMap* mv =
                 std::get_if<::flutter::EncodableMap>(&v)) {
    result = result * 31 + PigeonInternalDeepHash(*mv);
  } else {
    std::visit(
        [&result](const auto& val) {
          using T = std::decay_t<decltype(val)>;
          if constexpr (!std::is_same_v<T, double> &&
                        !std::is_same_v<T, ::flutter::EncodableList> &&
                        !std::is_same_v<T, ::flutter::EncodableMap> &&
                        !std::is_same_v<T, std::monostate> &&
                        !std::is_same_v<T, ::flutter::CustomEncodableValue>) {
            result = result * 31 + PigeonInternalDeepHash(val);
          }
        },
        v);
  }
  return result;
}

template <typename T>
std::string PigeonInternalToString(const T& v);

std::string PigeonInternalToString(const bool& v);

template <typename T>
std::string PigeonInternalToString(const std::vector<T>& v);

template <typename K, typename V>
std::string PigeonInternalToString(const std::map<K, V>& v);

template <typename T>
std::string PigeonInternalToString(const std::optional<T>& v);

template <typename T>
std::string PigeonInternalToString(const std::unique_ptr<T>& v);

std::string PigeonInternalToString(const ::flutter::EncodableValue& v);

template <typename T>
std::string PigeonInternalToString(const T& v) {
  std::stringstream ss;
  if constexpr (std::is_enum_v<T>) {
    ss << static_cast<int>(v);
  } else {
    ss << v;
  }
  return ss.str();
}

std::string PigeonInternalToString(const bool& v) {
  return v ? "true" : "false";
}

template <typename T>
std::string PigeonInternalToString(const std::vector<T>& v) {
  std::stringstream ss;
  ss << "[";
  for (size_t i = 0; i < v.size(); ++i) {
    if (i > 0) {
      ss << ", ";
    }
    ss << PigeonInternalToString(v[i]);
  }
  ss << "]";
  return ss.str();
}

template <typename K, typename V>
std::string PigeonInternalToString(const std::map<K, V>& v) {
  std::stringstream ss;
  ss << "{";
  bool first = true;
  for (const auto& kv : v) {
    if (!first) {
      ss << ", ";
    }
    first = false;
    ss << PigeonInternalToString(kv.first) << ": " << PigeonInternalToString(kv.second);
  }
  ss << "}";
  return ss.str();
}

template <typename T>
std::string PigeonInternalToString(const std::optional<T>& v) {
  return v ? PigeonInternalToString(*v) : "null";
}

template <typename T>
std::string PigeonInternalToString(const std::unique_ptr<T>& v) {
  return v ? PigeonInternalToString(*v) : "null";
}

std::string PigeonInternalToString(const ::flutter::EncodableValue& v) {
  return std::visit(
      [](const auto& val) {
        using T = std::decay_t<decltype(val)>;
        if constexpr (std::is_same_v<T, std::monostate>) {
          return std::string("null");
        } else if constexpr (std::is_same_v<T, bool>) {
          return val ? std::string("true") : std::string("false");
        } else if constexpr (std::is_same_v<T, std::string>) {
          return "\"" + val + "\"";
        } else if constexpr (std::is_same_v<T, ::flutter::CustomEncodableValue>) {
          return std::string("[custom]");
        } else {
          return PigeonInternalToString(val);
        }
      },
      v);
}
}

NetworkMessage::NetworkMessage(
  const NetworkReachabilityMessage& reachability,
  int64_t transports,
  bool is_metered,
  bool is_constrained)
 : reachability_(reachability),
    transports_(transports),
    is_metered_(is_metered),
    is_constrained_(is_constrained) {}

NetworkMessage::NetworkMessage(
  const NetworkKindMessage* kind,
  const NetworkReachabilityMessage& reachability,
  int64_t transports,
  bool is_metered,
  bool is_constrained,
  const int64_t* link_downstream_kbps)
 : kind_(kind ? std::optional<NetworkKindMessage>(*kind) : std::nullopt),
    reachability_(reachability),
    transports_(transports),
    is_metered_(is_metered),
    is_constrained_(is_constrained),
    link_downstream_kbps_(link_downstream_kbps ? std::optional<int64_t>(*link_downstream_kbps) : std::nullopt) {}

const NetworkKindMessage* NetworkMessage::kind() const {
  return kind_ ? &(*kind_) : nullptr;
}

void NetworkMessage::set_kind(const NetworkKindMessage* value_arg) {
  kind_ = value_arg ? std::optional<NetworkKindMessage>(*value_arg) : std::nullopt;
}

void NetworkMessage::set_kind(const NetworkKindMessage& value_arg) {
  kind_ = value_arg;
}

const NetworkReachabilityMessage& NetworkMessage::reachability() const {
  return reachability_;
}

void NetworkMessage::set_reachability(const NetworkReachabilityMessage& value_arg) {
  reachability_ = value_arg;
}

int64_t NetworkMessage::transports() const {
  return transports_;
}

void NetworkMessage::set_transports(int64_t value_arg) {
  transports_ = value_arg;
}

bool NetworkMessage::is_metered() const {
  return is_metered_;
}

void NetworkMessage::set_is_metered(bool value_arg) {
  is_metered_ = value_arg;
}

bool NetworkMessage::is_constrained() const {
  return is_constrained_;
}

void NetworkMessage::set_is_constrained(bool value_arg) {
  is_constrained_ = value_arg;
}

const int64_t* NetworkMessage::link_downstream_kbps() const {
  return link_downstream_kbps_ ? &(*link_downstream_kbps_) : nullptr;
}

void NetworkMessage::set_link_downstream_kbps(const int64_t* value_arg) {
  link_downstream_kbps_ = value_arg ? std::optional<int64_t>(*value_arg) : std::nullopt;
}

void NetworkMessage::set_link_downstream_kbps(int64_t value_arg) {
  link_downstream_kbps_ = value_arg;
}

EncodableList NetworkMessage::ToEncodableList() const {
  EncodableList list;
  list.reserve(6);
  list.push_back(kind_ ? CustomEncodableValue(*kind_) : EncodableValue());
  list.push_back(CustomEncodableValue(reachability_));
  list.push_back(EncodableValue(transports_));
  list.push_back(EncodableValue(is_metered_));
  list.push_back(EncodableValue(is_constrained_));
  list.push_back(link_downstream_kbps_ ? EncodableValue(*link_downstream_kbps_) : EncodableValue());
  return list;
}

NetworkMessage NetworkMessage::FromEncodableList(const EncodableList& list) {
  NetworkMessage decoded(
    std::any_cast<const NetworkReachabilityMessage&>(std::get<CustomEncodableValue>(list[1])),
    std::get<int64_t>(list[2]),
    std::get<bool>(list[3]),
    std::get<bool>(list[4]));
  auto& encodable_kind = list[0];
  if (!encodable_kind.IsNull()) {
    decoded.set_kind(std::any_cast<const NetworkKindMessage&>(std::get<CustomEncodableValue>(encodable_kind)));
  }
  auto& encodable_link_downstream_kbps = list[5];
  if (!encodable_link_downstream_kbps.IsNull()) {
    decoded.set_link_downstream_kbps(std::get<int64_t>(encodable_link_downstream_kbps));
  }
  return decoded;
}

bool NetworkMessage::operator==(const NetworkMessage& other) const {
  return PigeonInternalDeepEquals(kind_, other.kind_) && PigeonInternalDeepEquals(reachability_, other.reachability_) && PigeonInternalDeepEquals(transports_, other.transports_) && PigeonInternalDeepEquals(is_metered_, other.is_metered_) && PigeonInternalDeepEquals(is_constrained_, other.is_constrained_) && PigeonInternalDeepEquals(link_downstream_kbps_, other.link_downstream_kbps_);
}

bool NetworkMessage::operator!=(const NetworkMessage& other) const {
  return !(*this == other);
}

size_t NetworkMessage::Hash() const {
  size_t result = 1;
  result = result * 31 + PigeonInternalDeepHash(kind_);
  result = result * 31 + PigeonInternalDeepHash(reachability_);
  result = result * 31 + PigeonInternalDeepHash(transports_);
  result = result * 31 + PigeonInternalDeepHash(is_metered_);
  result = result * 31 + PigeonInternalDeepHash(is_constrained_);
  result = result * 31 + PigeonInternalDeepHash(link_downstream_kbps_);
  return result;
}

std::ostream& operator<<(
  std::ostream& os,
  const NetworkMessage& obj) {
  os << "NetworkMessage(";
  os << "kind: ";
  if (obj.kind_) {
    os << PigeonInternalToString(*obj.kind_);
  }
  else {
    os << "null";
  }
  os << ", reachability: ";
  os << PigeonInternalToString(obj.reachability_);
  os << ", transports: ";
  os << PigeonInternalToString(obj.transports_);
  os << ", is_metered: ";
  os << PigeonInternalToString(obj.is_metered_);
  os << ", is_constrained: ";
  os << PigeonInternalToString(obj.is_constrained_);
  os << ", link_downstream_kbps: ";
  if (obj.link_downstream_kbps_) {
    os << PigeonInternalToString(*obj.link_downstream_kbps_);
  }
  else {
    os << "null";
  }
  os << ")";
  return os;
}

size_t PigeonInternalDeepHash(const NetworkMessage& v) {
  return v.Hash();
}

PigeonInternalCodecSerializer::PigeonInternalCodecSerializer() {}

EncodableValue PigeonInternalCodecSerializer::ReadValueOfType(
  uint8_t type,
  ::flutter::ByteStreamReader* stream) const {
  switch (type) {
    case 129: {
        const auto& encodable_enum_arg = ReadValue(stream);
        const int64_t enum_arg_value = encodable_enum_arg.IsNull() ? 0 : encodable_enum_arg.LongValue();
        return encodable_enum_arg.IsNull() ? EncodableValue() : CustomEncodableValue(static_cast<NetworkKindMessage>(enum_arg_value));
      }
    case 130: {
        const auto& encodable_enum_arg = ReadValue(stream);
        const int64_t enum_arg_value = encodable_enum_arg.IsNull() ? 0 : encodable_enum_arg.LongValue();
        return encodable_enum_arg.IsNull() ? EncodableValue() : CustomEncodableValue(static_cast<NetworkReachabilityMessage>(enum_arg_value));
      }
    case 131: {
        return CustomEncodableValue(NetworkMessage::FromEncodableList(std::get<EncodableList>(ReadValue(stream))));
      }
    default:
      return ::flutter::StandardCodecSerializer::ReadValueOfType(type, stream);
    }
}

void PigeonInternalCodecSerializer::WriteValue(
  const EncodableValue& value,
  ::flutter::ByteStreamWriter* stream) const {
  if (const CustomEncodableValue* custom_value = std::get_if<CustomEncodableValue>(&value)) {
    if (custom_value->type() == typeid(NetworkKindMessage)) {
      stream->WriteByte(129);
      WriteValue(EncodableValue(static_cast<int>(std::any_cast<NetworkKindMessage>(*custom_value))), stream);
      return;
    }
    if (custom_value->type() == typeid(NetworkReachabilityMessage)) {
      stream->WriteByte(130);
      WriteValue(EncodableValue(static_cast<int>(std::any_cast<NetworkReachabilityMessage>(*custom_value))), stream);
      return;
    }
    if (custom_value->type() == typeid(NetworkMessage)) {
      stream->WriteByte(131);
      WriteValue(EncodableValue(std::any_cast<NetworkMessage>(*custom_value).ToEncodableList()), stream);
      return;
    }
  }
  ::flutter::StandardCodecSerializer::WriteValue(value, stream);
}

const ::flutter::StandardMessageCodec& NetworkHostApi::GetCodec() {
  return ::flutter::StandardMessageCodec::GetInstance(&PigeonInternalCodecSerializer::GetInstance());
}

void NetworkHostApi::SetUp(
  ::flutter::BinaryMessenger* binary_messenger,
  NetworkHostApi* api) {
  NetworkHostApi::SetUp(binary_messenger, api, "");
}

void NetworkHostApi::SetUp(
  ::flutter::BinaryMessenger* binary_messenger,
  NetworkHostApi* api,
  const std::string& message_channel_suffix) {
  const std::string prepended_suffix = message_channel_suffix.length() > 0 ? std::string(".") + message_channel_suffix : "";
  {
    BasicMessageChannel<> channel(binary_messenger, "dev.flutter.pigeon.daemon.NetworkHostApi.read" + prepended_suffix, &GetCodec());
    if (api != nullptr) {
      channel.SetMessageHandler([api](const EncodableValue& message, const ::flutter::MessageReply<EncodableValue>& reply) {
        try {
          ErrorOr<NetworkMessage> output = api->Read();
          if (output.has_error()) {
            reply(WrapError(output.error()));
            return;
          }
          EncodableList wrapped;
          wrapped.push_back(CustomEncodableValue(std::move(output).TakeValue()));
          reply(EncodableValue(std::move(wrapped)));
        } catch (const std::exception& exception) {
          reply(WrapError(exception.what()));
        }
      });
    } else {
      channel.SetMessageHandler(nullptr);
    }
  }
  {
    BasicMessageChannel<> channel(binary_messenger, "dev.flutter.pigeon.daemon.NetworkHostApi.listen" + prepended_suffix, &GetCodec());
    if (api != nullptr) {
      channel.SetMessageHandler([api](const EncodableValue& message, const ::flutter::MessageReply<EncodableValue>& reply) {
        try {
          const auto& args = std::get<EncodableList>(message);
          const auto& encodable_is_listening_arg = args.at(0);
          if (encodable_is_listening_arg.IsNull()) {
            reply(WrapError("is_listening_arg unexpectedly null."));
            return;
          }
          const auto& is_listening_arg = std::get<bool>(encodable_is_listening_arg);
          ErrorOr<std::optional<NetworkMessage>> output = api->Listen(is_listening_arg);
          if (output.has_error()) {
            reply(WrapError(output.error()));
            return;
          }
          EncodableList wrapped;
          auto output_optional = std::move(output).TakeValue();
          if (output_optional) {
            wrapped.push_back(CustomEncodableValue(std::move(output_optional).value()));
          } else {
            wrapped.push_back(EncodableValue());
          }
          reply(EncodableValue(std::move(wrapped)));
        } catch (const std::exception& exception) {
          reply(WrapError(exception.what()));
        }
      });
    } else {
      channel.SetMessageHandler(nullptr);
    }
  }
  {
    BasicMessageChannel<> channel(binary_messenger, "dev.flutter.pigeon.daemon.NetworkHostApi.setProbeUrl" + prepended_suffix, &GetCodec());
    if (api != nullptr) {
      channel.SetMessageHandler([api](const EncodableValue& message, const ::flutter::MessageReply<EncodableValue>& reply) {
        try {
          const auto& args = std::get<EncodableList>(message);
          const auto& encodable_url_arg = args.at(0);
          const auto* url_arg = std::get_if<std::string>(&encodable_url_arg);
          std::optional<FlutterError> output = api->SetProbeUrl(url_arg);
          if (output.has_value()) {
            reply(WrapError(output.value()));
            return;
          }
          EncodableList wrapped;
          wrapped.push_back(EncodableValue());
          reply(EncodableValue(std::move(wrapped)));
        } catch (const std::exception& exception) {
          reply(WrapError(exception.what()));
        }
      });
    } else {
      channel.SetMessageHandler(nullptr);
    }
  }
  {
    BasicMessageChannel<> channel(binary_messenger, "dev.flutter.pigeon.daemon.NetworkHostApi.revalidate" + prepended_suffix, &GetCodec());
    if (api != nullptr) {
      channel.SetMessageHandler([api](const EncodableValue& message, const ::flutter::MessageReply<EncodableValue>& reply) {
        try {
          api->Revalidate([reply](ErrorOr<NetworkMessage>&& output) {
            if (output.has_error()) {
              reply(WrapError(output.error()));
              return;
            }
            EncodableList wrapped;
            wrapped.push_back(CustomEncodableValue(std::move(output).TakeValue()));
            reply(EncodableValue(std::move(wrapped)));
          });
        } catch (const std::exception& exception) {
          reply(WrapError(exception.what()));
        }
      });
    } else {
      channel.SetMessageHandler(nullptr);
    }
  }
  {
    BasicMessageChannel<> channel(binary_messenger, "dev.flutter.pigeon.daemon.NetworkHostApi.confirm" + prepended_suffix, &GetCodec());
    if (api != nullptr) {
      channel.SetMessageHandler([api](const EncodableValue& message, const ::flutter::MessageReply<EncodableValue>& reply) {
        try {
          std::optional<FlutterError> output = api->Confirm();
          if (output.has_value()) {
            reply(WrapError(output.value()));
            return;
          }
          EncodableList wrapped;
          wrapped.push_back(EncodableValue());
          reply(EncodableValue(std::move(wrapped)));
        } catch (const std::exception& exception) {
          reply(WrapError(exception.what()));
        }
      });
    } else {
      channel.SetMessageHandler(nullptr);
    }
  }
}

EncodableValue NetworkHostApi::WrapError(std::string_view error_message) {
  return EncodableValue(EncodableList{
    EncodableValue(std::string(error_message)),
    EncodableValue("Error"),
    EncodableValue()
  });
}

EncodableValue NetworkHostApi::WrapError(const FlutterError& error) {
  return EncodableValue(EncodableList{
    EncodableValue(error.code()),
    EncodableValue(error.message()),
    error.details()
  });
}

NetworkFlutterApi::NetworkFlutterApi(::flutter::BinaryMessenger* binary_messenger)
 : binary_messenger_(binary_messenger),
    message_channel_suffix_("") {}

NetworkFlutterApi::NetworkFlutterApi(
  ::flutter::BinaryMessenger* binary_messenger,
  const std::string& message_channel_suffix)
 : binary_messenger_(binary_messenger),
    message_channel_suffix_(message_channel_suffix.length() > 0 ? std::string(".") + message_channel_suffix : "") {}

const ::flutter::StandardMessageCodec& NetworkFlutterApi::GetCodec() {
  return ::flutter::StandardMessageCodec::GetInstance(&PigeonInternalCodecSerializer::GetInstance());
}

void NetworkFlutterApi::Changed(
  const NetworkMessage& value_arg,
  std::function<void(void)>&& on_success,
  std::function<void(const FlutterError&)>&& on_error) {
  const std::string channel_name = "dev.flutter.pigeon.daemon.NetworkFlutterApi.changed" + message_channel_suffix_;
  BasicMessageChannel<> channel(binary_messenger_, channel_name, &GetCodec());
  EncodableValue encoded_api_arguments = EncodableValue(EncodableList{
    CustomEncodableValue(value_arg),
  });
  channel.Send(encoded_api_arguments, [channel_name, on_success = std::move(on_success), on_error = std::move(on_error)](const uint8_t* reply, size_t reply_size) {
    std::unique_ptr<EncodableValue> response = GetCodec().DecodeMessage(reply, reply_size);
    const auto& encodable_return_value = *response;
    const auto* list_return_value = std::get_if<EncodableList>(&encodable_return_value);
    if (list_return_value) {
      if (list_return_value->size() > 1) {
        on_error(FlutterError(std::get<std::string>(list_return_value->at(0)), std::get<std::string>(list_return_value->at(1)), list_return_value->at(2)));
      } else {
        on_success();
      }
    } else {
      on_error(CreateConnectionError(channel_name));
    }
  });
}
}
