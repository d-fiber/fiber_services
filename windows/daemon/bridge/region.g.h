#ifndef PIGEON_REGION_G_H_
#define PIGEON_REGION_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_region {
class FlutterError {
 public:
  explicit FlutterError(const std::string& code)
    : code_(code) {}
  explicit FlutterError(const std::string& code, const std::string& message)
    : code_(code), message_(message) {}
  explicit FlutterError(const std::string& code, const std::string& message, const ::flutter::EncodableValue& details)
    : code_(code), message_(message), details_(details) {}

  const std::string& code() const { return code_; }
  const std::string& message() const { return message_; }
  const ::flutter::EncodableValue& details() const { return details_; }

 private:
  std::string code_;
  std::string message_;
  ::flutter::EncodableValue details_;
};

template<class T> class ErrorOr {
 public:
  ErrorOr(const T& rhs) : v_(rhs) {}
  ErrorOr(const T&& rhs) : v_(std::move(rhs)) {}
  ErrorOr(const FlutterError& rhs) : v_(rhs) {}
  ErrorOr(const FlutterError&& rhs) : v_(std::move(rhs)) {}

  bool has_error() const { return std::holds_alternative<FlutterError>(v_); }
  const T& value() const { return std::get<T>(v_); };
  const FlutterError& error() const { return std::get<FlutterError>(v_); };

 private:
  friend class RegionHostApi;
  friend class RegionFlutterApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

class RegionMessage {
 public:
  explicit RegionMessage(const std::string& time_zone_id);

  const std::string& time_zone_id() const;
  void set_time_zone_id(std::string_view value_arg);

  bool operator==(const RegionMessage& other) const;
  bool operator!=(const RegionMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const RegionMessage& obj);
 private:
  static RegionMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class RegionHostApi;
  friend class RegionFlutterApi;
  friend class PigeonInternalCodecSerializer;
  std::string time_zone_id_;
};

class PigeonInternalCodecSerializer : public ::flutter::StandardCodecSerializer {
 public:
  PigeonInternalCodecSerializer();
  inline static PigeonInternalCodecSerializer& GetInstance() {
    static PigeonInternalCodecSerializer sInstance;
    return sInstance;
  }

  void WriteValue(
    const ::flutter::EncodableValue& value,
    ::flutter::ByteStreamWriter* stream) const override;
 protected:
  ::flutter::EncodableValue ReadValueOfType(
    uint8_t type,
    ::flutter::ByteStreamReader* stream) const override;
};

class RegionHostApi {
 public:
  RegionHostApi(const RegionHostApi&) = delete;
  RegionHostApi& operator=(const RegionHostApi&) = delete;
  virtual ~RegionHostApi() {}
  virtual ErrorOr<RegionMessage> Read() = 0;
  virtual ErrorOr<std::optional<RegionMessage>> Listen(bool is_listening) = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    RegionHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    RegionHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  RegionHostApi() = default;
};
class RegionFlutterApi {
 public:
  RegionFlutterApi(::flutter::BinaryMessenger* binary_messenger);
  RegionFlutterApi(
    ::flutter::BinaryMessenger* binary_messenger,
    const std::string& message_channel_suffix);
  static const ::flutter::StandardMessageCodec& GetCodec();
  void Changed(
    const RegionMessage& value,
    std::function<void(void)>&& on_success,
    std::function<void(const FlutterError&)>&& on_error);
 private:
  ::flutter::BinaryMessenger* binary_messenger_;
  std::string message_channel_suffix_;
};
}
#endif
