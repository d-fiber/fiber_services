#ifndef PIGEON_STORAGE_G_H_
#define PIGEON_STORAGE_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_storage {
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
  friend class StorageHostApi;
  friend class StorageFlutterApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

class StorageMessage {
 public:
  explicit StorageMessage(
    int64_t total_bytes,
    int64_t free_bytes);

  int64_t total_bytes() const;
  void set_total_bytes(int64_t value_arg);

  int64_t free_bytes() const;
  void set_free_bytes(int64_t value_arg);

  bool operator==(const StorageMessage& other) const;
  bool operator!=(const StorageMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const StorageMessage& obj);
 private:
  static StorageMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class StorageHostApi;
  friend class StorageFlutterApi;
  friend class PigeonInternalCodecSerializer;
  int64_t total_bytes_;
  int64_t free_bytes_;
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

class StorageHostApi {
 public:
  StorageHostApi(const StorageHostApi&) = delete;
  StorageHostApi& operator=(const StorageHostApi&) = delete;
  virtual ~StorageHostApi() {}
  virtual ErrorOr<std::optional<StorageMessage>> Read() = 0;
  virtual ErrorOr<std::optional<StorageMessage>> Listen(bool is_listening) = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    StorageHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    StorageHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  StorageHostApi() = default;
};
class StorageFlutterApi {
 public:
  StorageFlutterApi(::flutter::BinaryMessenger* binary_messenger);
  StorageFlutterApi(
    ::flutter::BinaryMessenger* binary_messenger,
    const std::string& message_channel_suffix);
  static const ::flutter::StandardMessageCodec& GetCodec();
  void Changed(
    const StorageMessage& value,
    std::function<void(void)>&& on_success,
    std::function<void(const FlutterError&)>&& on_error);
 private:
  ::flutter::BinaryMessenger* binary_messenger_;
  std::string message_channel_suffix_;
};
}
#endif
