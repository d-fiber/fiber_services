#ifndef PIGEON_BATTERY_G_H_
#define PIGEON_BATTERY_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_battery {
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
  friend class BatteryHostApi;
  friend class BatteryFlutterApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

enum class BatteryStateMessage {
  kUnknown = 0,
  kNoBattery = 1,
  kCharging = 2,
  kDischarging = 3,
  kFull = 4,
  kNotCharging = 5
};

class BatteryMessage {
 public:
  explicit BatteryMessage(
    const BatteryStateMessage& state,
    bool is_power_saving);

  explicit BatteryMessage(
    const int64_t* level,
    const BatteryStateMessage& state,
    bool is_power_saving);

  const int64_t* level() const;
  void set_level(const int64_t* value_arg);
  void set_level(int64_t value_arg);

  const BatteryStateMessage& state() const;
  void set_state(const BatteryStateMessage& value_arg);

  bool is_power_saving() const;
  void set_is_power_saving(bool value_arg);

  bool operator==(const BatteryMessage& other) const;
  bool operator!=(const BatteryMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const BatteryMessage& obj);
 private:
  static BatteryMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class BatteryHostApi;
  friend class BatteryFlutterApi;
  friend class PigeonInternalCodecSerializer;
  std::optional<int64_t> level_;
  BatteryStateMessage state_;
  bool is_power_saving_;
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

class BatteryHostApi {
 public:
  BatteryHostApi(const BatteryHostApi&) = delete;
  BatteryHostApi& operator=(const BatteryHostApi&) = delete;
  virtual ~BatteryHostApi() {}
  virtual ErrorOr<BatteryMessage> Read() = 0;
  virtual ErrorOr<std::optional<BatteryMessage>> Listen(bool is_listening) = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    BatteryHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    BatteryHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  BatteryHostApi() = default;
};
class BatteryFlutterApi {
 public:
  BatteryFlutterApi(::flutter::BinaryMessenger* binary_messenger);
  BatteryFlutterApi(
    ::flutter::BinaryMessenger* binary_messenger,
    const std::string& message_channel_suffix);
  static const ::flutter::StandardMessageCodec& GetCodec();
  void Changed(
    const BatteryMessage& value,
    std::function<void(void)>&& on_success,
    std::function<void(const FlutterError&)>&& on_error);
 private:
  ::flutter::BinaryMessenger* binary_messenger_;
  std::string message_channel_suffix_;
};
}
#endif
