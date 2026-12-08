#ifndef PIGEON_MEMORY_G_H_
#define PIGEON_MEMORY_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_memory {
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
  friend class MemoryHostApi;
  friend class MemoryFlutterApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

enum class MemoryPressureMessage {
  kNormal = 0,
  kWarning = 1,
  kCritical = 2
};

class MemoryMessage {
 public:
  explicit MemoryMessage(int64_t total_bytes);

  explicit MemoryMessage(
    int64_t total_bytes,
    const int64_t* available_bytes,
    const MemoryPressureMessage* pressure);

  int64_t total_bytes() const;
  void set_total_bytes(int64_t value_arg);

  const int64_t* available_bytes() const;
  void set_available_bytes(const int64_t* value_arg);
  void set_available_bytes(int64_t value_arg);

  const MemoryPressureMessage* pressure() const;
  void set_pressure(const MemoryPressureMessage* value_arg);
  void set_pressure(const MemoryPressureMessage& value_arg);

  bool operator==(const MemoryMessage& other) const;
  bool operator!=(const MemoryMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const MemoryMessage& obj);
 private:
  static MemoryMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class MemoryHostApi;
  friend class MemoryFlutterApi;
  friend class PigeonInternalCodecSerializer;
  int64_t total_bytes_;
  std::optional<int64_t> available_bytes_;
  std::optional<MemoryPressureMessage> pressure_;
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

class MemoryHostApi {
 public:
  MemoryHostApi(const MemoryHostApi&) = delete;
  MemoryHostApi& operator=(const MemoryHostApi&) = delete;
  virtual ~MemoryHostApi() {}
  virtual ErrorOr<std::optional<MemoryMessage>> Read() = 0;
  virtual ErrorOr<std::optional<MemoryMessage>> Listen(bool is_listening) = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    MemoryHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    MemoryHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  MemoryHostApi() = default;
};
class MemoryFlutterApi {
 public:
  MemoryFlutterApi(::flutter::BinaryMessenger* binary_messenger);
  MemoryFlutterApi(
    ::flutter::BinaryMessenger* binary_messenger,
    const std::string& message_channel_suffix);
  static const ::flutter::StandardMessageCodec& GetCodec();
  void Changed(
    const MemoryMessage& value,
    std::function<void(void)>&& on_success,
    std::function<void(const FlutterError&)>&& on_error);
 private:
  ::flutter::BinaryMessenger* binary_messenger_;
  std::string message_channel_suffix_;
};
}
#endif
