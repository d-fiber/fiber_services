#ifndef PIGEON_IDENTITY_G_H_
#define PIGEON_IDENTITY_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_identity {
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
  friend class IdentityHostApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

class AppMessage {
 public:
  explicit AppMessage(
    const std::string& name,
    const std::string& package_name,
    const std::string& version,
    const std::string& build_number);

  explicit AppMessage(
    const std::string& name,
    const std::string& package_name,
    const std::string& version,
    const std::string& build_number,
    const bool* is_sandboxed,
    const bool* is_elevated);

  const std::string& name() const;
  void set_name(std::string_view value_arg);

  const std::string& package_name() const;
  void set_package_name(std::string_view value_arg);

  const std::string& version() const;
  void set_version(std::string_view value_arg);

  const std::string& build_number() const;
  void set_build_number(std::string_view value_arg);

  const bool* is_sandboxed() const;
  void set_is_sandboxed(const bool* value_arg);
  void set_is_sandboxed(bool value_arg);

  const bool* is_elevated() const;
  void set_is_elevated(const bool* value_arg);
  void set_is_elevated(bool value_arg);

  bool operator==(const AppMessage& other) const;
  bool operator!=(const AppMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const AppMessage& obj);
 private:
  static AppMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class IdentityMessage;
  friend class IdentityHostApi;
  friend class PigeonInternalCodecSerializer;
  std::string name_;
  std::string package_name_;
  std::string version_;
  std::string build_number_;
  std::optional<bool> is_sandboxed_;
  std::optional<bool> is_elevated_;
};

class HardwareMessage {
 public:
  explicit HardwareMessage(
    const std::string& os_name,
    const std::string& os_version);

  explicit HardwareMessage(
    const std::string* manufacturer,
    const std::string* model,
    const std::string& os_name,
    const std::string& os_version,
    const bool* has_haptics);

  const std::string* manufacturer() const;
  void set_manufacturer(const std::string_view* value_arg);
  void set_manufacturer(std::string_view value_arg);

  const std::string* model() const;
  void set_model(const std::string_view* value_arg);
  void set_model(std::string_view value_arg);

  const std::string& os_name() const;
  void set_os_name(std::string_view value_arg);

  const std::string& os_version() const;
  void set_os_version(std::string_view value_arg);

  const bool* has_haptics() const;
  void set_has_haptics(const bool* value_arg);
  void set_has_haptics(bool value_arg);

  bool operator==(const HardwareMessage& other) const;
  bool operator!=(const HardwareMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const HardwareMessage& obj);
 private:
  static HardwareMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class IdentityMessage;
  friend class IdentityHostApi;
  friend class PigeonInternalCodecSerializer;
  std::optional<std::string> manufacturer_;
  std::optional<std::string> model_;
  std::string os_name_;
  std::string os_version_;
  std::optional<bool> has_haptics_;
};

class IdentityMessage {
 public:
  explicit IdentityMessage(
    const AppMessage& app,
    const HardwareMessage& hardware);

  ~IdentityMessage() = default;
  IdentityMessage(const IdentityMessage& other);
  IdentityMessage& operator=(const IdentityMessage& other);
  IdentityMessage(IdentityMessage&& other) = default;
  IdentityMessage& operator=(IdentityMessage&& other) noexcept = default;
  const AppMessage& app() const;
  void set_app(const AppMessage& value_arg);

  const HardwareMessage& hardware() const;
  void set_hardware(const HardwareMessage& value_arg);

  bool operator==(const IdentityMessage& other) const;
  bool operator!=(const IdentityMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const IdentityMessage& obj);
 private:
  static IdentityMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class IdentityHostApi;
  friend class PigeonInternalCodecSerializer;
  std::unique_ptr<AppMessage> app_;
  std::unique_ptr<HardwareMessage> hardware_;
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

class IdentityHostApi {
 public:
  IdentityHostApi(const IdentityHostApi&) = delete;
  IdentityHostApi& operator=(const IdentityHostApi&) = delete;
  virtual ~IdentityHostApi() {}
  virtual ErrorOr<IdentityMessage> Read() = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    IdentityHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    IdentityHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  IdentityHostApi() = default;
};
}
#endif
