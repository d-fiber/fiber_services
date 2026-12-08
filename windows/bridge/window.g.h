#ifndef PIGEON_WINDOW_G_H_
#define PIGEON_WINDOW_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_window {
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
  friend class WindowHostApi;
  friend class WindowFlutterApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

class WindowMessage {
 public:
  explicit WindowMessage(
    bool is_maximized,
    bool is_fullscreen,
    bool is_minimized);

  bool is_maximized() const;
  void set_is_maximized(bool value_arg);

  bool is_fullscreen() const;
  void set_is_fullscreen(bool value_arg);

  bool is_minimized() const;
  void set_is_minimized(bool value_arg);

  bool operator==(const WindowMessage& other) const;
  bool operator!=(const WindowMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const WindowMessage& obj);
 private:
  static WindowMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class WindowHostApi;
  friend class WindowFlutterApi;
  friend class PigeonInternalCodecSerializer;
  bool is_maximized_;
  bool is_fullscreen_;
  bool is_minimized_;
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

class WindowHostApi {
 public:
  WindowHostApi(const WindowHostApi&) = delete;
  WindowHostApi& operator=(const WindowHostApi&) = delete;
  virtual ~WindowHostApi() {}
  virtual ErrorOr<std::optional<WindowMessage>> Read() = 0;
  virtual ErrorOr<std::optional<WindowMessage>> Listen(bool is_listening) = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    WindowHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    WindowHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  WindowHostApi() = default;
};
class WindowFlutterApi {
 public:
  WindowFlutterApi(::flutter::BinaryMessenger* binary_messenger);
  WindowFlutterApi(
    ::flutter::BinaryMessenger* binary_messenger,
    const std::string& message_channel_suffix);
  static const ::flutter::StandardMessageCodec& GetCodec();
  void Changed(
    const WindowMessage& value,
    std::function<void(void)>&& on_success,
    std::function<void(const FlutterError&)>&& on_error);
 private:
  ::flutter::BinaryMessenger* binary_messenger_;
  std::string message_channel_suffix_;
};
}
#endif
