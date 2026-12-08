#undef _HAS_EXCEPTIONS

#include "identity.g.h"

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

namespace daemon_identity {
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

AppMessage::AppMessage(
  const std::string& name,
  const std::string& package_name,
  const std::string& version,
  const std::string& build_number)
 : name_(name),
    package_name_(package_name),
    version_(version),
    build_number_(build_number) {}

AppMessage::AppMessage(
  const std::string& name,
  const std::string& package_name,
  const std::string& version,
  const std::string& build_number,
  const bool* is_sandboxed,
  const bool* is_elevated)
 : name_(name),
    package_name_(package_name),
    version_(version),
    build_number_(build_number),
    is_sandboxed_(is_sandboxed ? std::optional<bool>(*is_sandboxed) : std::nullopt),
    is_elevated_(is_elevated ? std::optional<bool>(*is_elevated) : std::nullopt) {}

const std::string& AppMessage::name() const {
  return name_;
}

void AppMessage::set_name(std::string_view value_arg) {
  name_ = value_arg;
}

const std::string& AppMessage::package_name() const {
  return package_name_;
}

void AppMessage::set_package_name(std::string_view value_arg) {
  package_name_ = value_arg;
}

const std::string& AppMessage::version() const {
  return version_;
}

void AppMessage::set_version(std::string_view value_arg) {
  version_ = value_arg;
}

const std::string& AppMessage::build_number() const {
  return build_number_;
}

void AppMessage::set_build_number(std::string_view value_arg) {
  build_number_ = value_arg;
}

const bool* AppMessage::is_sandboxed() const {
  return is_sandboxed_ ? &(*is_sandboxed_) : nullptr;
}

void AppMessage::set_is_sandboxed(const bool* value_arg) {
  is_sandboxed_ = value_arg ? std::optional<bool>(*value_arg) : std::nullopt;
}

void AppMessage::set_is_sandboxed(bool value_arg) {
  is_sandboxed_ = value_arg;
}

const bool* AppMessage::is_elevated() const {
  return is_elevated_ ? &(*is_elevated_) : nullptr;
}

void AppMessage::set_is_elevated(const bool* value_arg) {
  is_elevated_ = value_arg ? std::optional<bool>(*value_arg) : std::nullopt;
}

void AppMessage::set_is_elevated(bool value_arg) {
  is_elevated_ = value_arg;
}

EncodableList AppMessage::ToEncodableList() const {
  EncodableList list;
  list.reserve(6);
  list.push_back(EncodableValue(name_));
  list.push_back(EncodableValue(package_name_));
  list.push_back(EncodableValue(version_));
  list.push_back(EncodableValue(build_number_));
  list.push_back(is_sandboxed_ ? EncodableValue(*is_sandboxed_) : EncodableValue());
  list.push_back(is_elevated_ ? EncodableValue(*is_elevated_) : EncodableValue());
  return list;
}

AppMessage AppMessage::FromEncodableList(const EncodableList& list) {
  AppMessage decoded(
    std::get<std::string>(list[0]),
    std::get<std::string>(list[1]),
    std::get<std::string>(list[2]),
    std::get<std::string>(list[3]));
  auto& encodable_is_sandboxed = list[4];
  if (!encodable_is_sandboxed.IsNull()) {
    decoded.set_is_sandboxed(std::get<bool>(encodable_is_sandboxed));
  }
  auto& encodable_is_elevated = list[5];
  if (!encodable_is_elevated.IsNull()) {
    decoded.set_is_elevated(std::get<bool>(encodable_is_elevated));
  }
  return decoded;
}

bool AppMessage::operator==(const AppMessage& other) const {
  return PigeonInternalDeepEquals(name_, other.name_) && PigeonInternalDeepEquals(package_name_, other.package_name_) && PigeonInternalDeepEquals(version_, other.version_) && PigeonInternalDeepEquals(build_number_, other.build_number_) && PigeonInternalDeepEquals(is_sandboxed_, other.is_sandboxed_) && PigeonInternalDeepEquals(is_elevated_, other.is_elevated_);
}

bool AppMessage::operator!=(const AppMessage& other) const {
  return !(*this == other);
}

size_t AppMessage::Hash() const {
  size_t result = 1;
  result = result * 31 + PigeonInternalDeepHash(name_);
  result = result * 31 + PigeonInternalDeepHash(package_name_);
  result = result * 31 + PigeonInternalDeepHash(version_);
  result = result * 31 + PigeonInternalDeepHash(build_number_);
  result = result * 31 + PigeonInternalDeepHash(is_sandboxed_);
  result = result * 31 + PigeonInternalDeepHash(is_elevated_);
  return result;
}

std::ostream& operator<<(
  std::ostream& os,
  const AppMessage& obj) {
  os << "AppMessage(";
  os << "name: ";
  os << PigeonInternalToString(obj.name_);
  os << ", package_name: ";
  os << PigeonInternalToString(obj.package_name_);
  os << ", version: ";
  os << PigeonInternalToString(obj.version_);
  os << ", build_number: ";
  os << PigeonInternalToString(obj.build_number_);
  os << ", is_sandboxed: ";
  if (obj.is_sandboxed_) {
    os << PigeonInternalToString(*obj.is_sandboxed_);
  }
  else {
    os << "null";
  }
  os << ", is_elevated: ";
  if (obj.is_elevated_) {
    os << PigeonInternalToString(*obj.is_elevated_);
  }
  else {
    os << "null";
  }
  os << ")";
  return os;
}

size_t PigeonInternalDeepHash(const AppMessage& v) {
  return v.Hash();
}

HardwareMessage::HardwareMessage(
  const std::string& os_name,
  const std::string& os_version)
 : os_name_(os_name),
    os_version_(os_version) {}

HardwareMessage::HardwareMessage(
  const std::string* manufacturer,
  const std::string* model,
  const std::string& os_name,
  const std::string& os_version,
  const bool* has_haptics)
 : manufacturer_(manufacturer ? std::optional<std::string>(*manufacturer) : std::nullopt),
    model_(model ? std::optional<std::string>(*model) : std::nullopt),
    os_name_(os_name),
    os_version_(os_version),
    has_haptics_(has_haptics ? std::optional<bool>(*has_haptics) : std::nullopt) {}

const std::string* HardwareMessage::manufacturer() const {
  return manufacturer_ ? &(*manufacturer_) : nullptr;
}

void HardwareMessage::set_manufacturer(const std::string_view* value_arg) {
  manufacturer_ = value_arg ? std::optional<std::string>(*value_arg) : std::nullopt;
}

void HardwareMessage::set_manufacturer(std::string_view value_arg) {
  manufacturer_ = value_arg;
}

const std::string* HardwareMessage::model() const {
  return model_ ? &(*model_) : nullptr;
}

void HardwareMessage::set_model(const std::string_view* value_arg) {
  model_ = value_arg ? std::optional<std::string>(*value_arg) : std::nullopt;
}

void HardwareMessage::set_model(std::string_view value_arg) {
  model_ = value_arg;
}

const std::string& HardwareMessage::os_name() const {
  return os_name_;
}

void HardwareMessage::set_os_name(std::string_view value_arg) {
  os_name_ = value_arg;
}

const std::string& HardwareMessage::os_version() const {
  return os_version_;
}

void HardwareMessage::set_os_version(std::string_view value_arg) {
  os_version_ = value_arg;
}

const bool* HardwareMessage::has_haptics() const {
  return has_haptics_ ? &(*has_haptics_) : nullptr;
}

void HardwareMessage::set_has_haptics(const bool* value_arg) {
  has_haptics_ = value_arg ? std::optional<bool>(*value_arg) : std::nullopt;
}

void HardwareMessage::set_has_haptics(bool value_arg) {
  has_haptics_ = value_arg;
}

EncodableList HardwareMessage::ToEncodableList() const {
  EncodableList list;
  list.reserve(5);
  list.push_back(manufacturer_ ? EncodableValue(*manufacturer_) : EncodableValue());
  list.push_back(model_ ? EncodableValue(*model_) : EncodableValue());
  list.push_back(EncodableValue(os_name_));
  list.push_back(EncodableValue(os_version_));
  list.push_back(has_haptics_ ? EncodableValue(*has_haptics_) : EncodableValue());
  return list;
}

HardwareMessage HardwareMessage::FromEncodableList(const EncodableList& list) {
  HardwareMessage decoded(
    std::get<std::string>(list[2]),
    std::get<std::string>(list[3]));
  auto& encodable_manufacturer = list[0];
  if (!encodable_manufacturer.IsNull()) {
    decoded.set_manufacturer(std::get<std::string>(encodable_manufacturer));
  }
  auto& encodable_model = list[1];
  if (!encodable_model.IsNull()) {
    decoded.set_model(std::get<std::string>(encodable_model));
  }
  auto& encodable_has_haptics = list[4];
  if (!encodable_has_haptics.IsNull()) {
    decoded.set_has_haptics(std::get<bool>(encodable_has_haptics));
  }
  return decoded;
}

bool HardwareMessage::operator==(const HardwareMessage& other) const {
  return PigeonInternalDeepEquals(manufacturer_, other.manufacturer_) && PigeonInternalDeepEquals(model_, other.model_) && PigeonInternalDeepEquals(os_name_, other.os_name_) && PigeonInternalDeepEquals(os_version_, other.os_version_) && PigeonInternalDeepEquals(has_haptics_, other.has_haptics_);
}

bool HardwareMessage::operator!=(const HardwareMessage& other) const {
  return !(*this == other);
}

size_t HardwareMessage::Hash() const {
  size_t result = 1;
  result = result * 31 + PigeonInternalDeepHash(manufacturer_);
  result = result * 31 + PigeonInternalDeepHash(model_);
  result = result * 31 + PigeonInternalDeepHash(os_name_);
  result = result * 31 + PigeonInternalDeepHash(os_version_);
  result = result * 31 + PigeonInternalDeepHash(has_haptics_);
  return result;
}

std::ostream& operator<<(
  std::ostream& os,
  const HardwareMessage& obj) {
  os << "HardwareMessage(";
  os << "manufacturer: ";
  if (obj.manufacturer_) {
    os << PigeonInternalToString(*obj.manufacturer_);
  }
  else {
    os << "null";
  }
  os << ", model: ";
  if (obj.model_) {
    os << PigeonInternalToString(*obj.model_);
  }
  else {
    os << "null";
  }
  os << ", os_name: ";
  os << PigeonInternalToString(obj.os_name_);
  os << ", os_version: ";
  os << PigeonInternalToString(obj.os_version_);
  os << ", has_haptics: ";
  if (obj.has_haptics_) {
    os << PigeonInternalToString(*obj.has_haptics_);
  }
  else {
    os << "null";
  }
  os << ")";
  return os;
}

size_t PigeonInternalDeepHash(const HardwareMessage& v) {
  return v.Hash();
}

IdentityMessage::IdentityMessage(
  const AppMessage& app,
  const HardwareMessage& hardware)
 : app_(std::make_unique<AppMessage>(app)),
    hardware_(std::make_unique<HardwareMessage>(hardware)) {}

IdentityMessage::IdentityMessage(const IdentityMessage& other)
 : app_(std::make_unique<AppMessage>(*other.app_)),
    hardware_(std::make_unique<HardwareMessage>(*other.hardware_)) {}

IdentityMessage& IdentityMessage::operator=(const IdentityMessage& other) {
  app_ = std::make_unique<AppMessage>(*other.app_);
  hardware_ = std::make_unique<HardwareMessage>(*other.hardware_);
  return *this;
}

const AppMessage& IdentityMessage::app() const {
  return *app_;
}

void IdentityMessage::set_app(const AppMessage& value_arg) {
  app_ = std::make_unique<AppMessage>(value_arg);
}

const HardwareMessage& IdentityMessage::hardware() const {
  return *hardware_;
}

void IdentityMessage::set_hardware(const HardwareMessage& value_arg) {
  hardware_ = std::make_unique<HardwareMessage>(value_arg);
}

EncodableList IdentityMessage::ToEncodableList() const {
  EncodableList list;
  list.reserve(2);
  list.push_back(CustomEncodableValue(*app_));
  list.push_back(CustomEncodableValue(*hardware_));
  return list;
}

IdentityMessage IdentityMessage::FromEncodableList(const EncodableList& list) {
  IdentityMessage decoded(
    std::any_cast<const AppMessage&>(std::get<CustomEncodableValue>(list[0])),
    std::any_cast<const HardwareMessage&>(std::get<CustomEncodableValue>(list[1])));
  return decoded;
}

bool IdentityMessage::operator==(const IdentityMessage& other) const {
  return PigeonInternalDeepEquals(app_, other.app_) && PigeonInternalDeepEquals(hardware_, other.hardware_);
}

bool IdentityMessage::operator!=(const IdentityMessage& other) const {
  return !(*this == other);
}

size_t IdentityMessage::Hash() const {
  size_t result = 1;
  result = result * 31 + PigeonInternalDeepHash(app_);
  result = result * 31 + PigeonInternalDeepHash(hardware_);
  return result;
}

std::ostream& operator<<(
  std::ostream& os,
  const IdentityMessage& obj) {
  os << "IdentityMessage(";
  os << "app: ";
  os << obj.app_;
  os << ", hardware: ";
  os << obj.hardware_;
  os << ")";
  return os;
}

size_t PigeonInternalDeepHash(const IdentityMessage& v) {
  return v.Hash();
}

PigeonInternalCodecSerializer::PigeonInternalCodecSerializer() {}

EncodableValue PigeonInternalCodecSerializer::ReadValueOfType(
  uint8_t type,
  ::flutter::ByteStreamReader* stream) const {
  switch (type) {
    case 129: {
        return CustomEncodableValue(AppMessage::FromEncodableList(std::get<EncodableList>(ReadValue(stream))));
      }
    case 130: {
        return CustomEncodableValue(HardwareMessage::FromEncodableList(std::get<EncodableList>(ReadValue(stream))));
      }
    case 131: {
        return CustomEncodableValue(IdentityMessage::FromEncodableList(std::get<EncodableList>(ReadValue(stream))));
      }
    default:
      return ::flutter::StandardCodecSerializer::ReadValueOfType(type, stream);
    }
}

void PigeonInternalCodecSerializer::WriteValue(
  const EncodableValue& value,
  ::flutter::ByteStreamWriter* stream) const {
  if (const CustomEncodableValue* custom_value = std::get_if<CustomEncodableValue>(&value)) {
    if (custom_value->type() == typeid(AppMessage)) {
      stream->WriteByte(129);
      WriteValue(EncodableValue(std::any_cast<AppMessage>(*custom_value).ToEncodableList()), stream);
      return;
    }
    if (custom_value->type() == typeid(HardwareMessage)) {
      stream->WriteByte(130);
      WriteValue(EncodableValue(std::any_cast<HardwareMessage>(*custom_value).ToEncodableList()), stream);
      return;
    }
    if (custom_value->type() == typeid(IdentityMessage)) {
      stream->WriteByte(131);
      WriteValue(EncodableValue(std::any_cast<IdentityMessage>(*custom_value).ToEncodableList()), stream);
      return;
    }
  }
  ::flutter::StandardCodecSerializer::WriteValue(value, stream);
}

const ::flutter::StandardMessageCodec& IdentityHostApi::GetCodec() {
  return ::flutter::StandardMessageCodec::GetInstance(&PigeonInternalCodecSerializer::GetInstance());
}

void IdentityHostApi::SetUp(
  ::flutter::BinaryMessenger* binary_messenger,
  IdentityHostApi* api) {
  IdentityHostApi::SetUp(binary_messenger, api, "");
}

void IdentityHostApi::SetUp(
  ::flutter::BinaryMessenger* binary_messenger,
  IdentityHostApi* api,
  const std::string& message_channel_suffix) {
  const std::string prepended_suffix = message_channel_suffix.length() > 0 ? std::string(".") + message_channel_suffix : "";
  {
    BasicMessageChannel<> channel(binary_messenger, "dev.flutter.pigeon.daemon.IdentityHostApi.read" + prepended_suffix, &GetCodec());
    if (api != nullptr) {
      channel.SetMessageHandler([api](const EncodableValue& message, const ::flutter::MessageReply<EncodableValue>& reply) {
        try {
          ErrorOr<IdentityMessage> output = api->Read();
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
}

EncodableValue IdentityHostApi::WrapError(std::string_view error_message) {
  return EncodableValue(EncodableList{
    EncodableValue(std::string(error_message)),
    EncodableValue("Error"),
    EncodableValue()
  });
}

EncodableValue IdentityHostApi::WrapError(const FlutterError& error) {
  return EncodableValue(EncodableList{
    EncodableValue(error.code()),
    EncodableValue(error.message()),
    error.details()
  });
}
}
