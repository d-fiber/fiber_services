#ifndef PIGEON_CPU_G_H_
#define PIGEON_CPU_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_cpu {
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
  friend class CpuHostApi;
  friend class CpuFlutterApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

enum class CpuArchitectureMessage {
  kArm64 = 0,
  kX64 = 1,
  kX86 = 2,
  kArm = 3,
  kOther = 4
};

class CpuMessage {
 public:
  explicit CpuMessage(
    int64_t cores,
    const std::string& model,
    const CpuArchitectureMessage& architecture);

  explicit CpuMessage(
    int64_t cores,
    const std::string& model,
    const CpuArchitectureMessage& architecture,
    const double* load);

  int64_t cores() const;
  void set_cores(int64_t value_arg);

  const std::string& model() const;
  void set_model(std::string_view value_arg);

  const CpuArchitectureMessage& architecture() const;
  void set_architecture(const CpuArchitectureMessage& value_arg);

  const double* load() const;
  void set_load(const double* value_arg);
  void set_load(double value_arg);

  bool operator==(const CpuMessage& other) const;
  bool operator!=(const CpuMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const CpuMessage& obj);
 private:
  static CpuMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class CpuHostApi;
  friend class CpuFlutterApi;
  friend class PigeonInternalCodecSerializer;
  int64_t cores_;
  std::string model_;
  CpuArchitectureMessage architecture_;
  std::optional<double> load_;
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

class CpuHostApi {
 public:
  CpuHostApi(const CpuHostApi&) = delete;
  CpuHostApi& operator=(const CpuHostApi&) = delete;
  virtual ~CpuHostApi() {}
  virtual ErrorOr<std::optional<CpuMessage>> Read() = 0;
  virtual ErrorOr<std::optional<CpuMessage>> Listen(bool is_listening) = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    CpuHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    CpuHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  CpuHostApi() = default;
};
class CpuFlutterApi {
 public:
  CpuFlutterApi(::flutter::BinaryMessenger* binary_messenger);
  CpuFlutterApi(
    ::flutter::BinaryMessenger* binary_messenger,
    const std::string& message_channel_suffix);
  static const ::flutter::StandardMessageCodec& GetCodec();
  void Changed(
    const CpuMessage& value,
    std::function<void(void)>&& on_success,
    std::function<void(const FlutterError&)>&& on_error);
 private:
  ::flutter::BinaryMessenger* binary_messenger_;
  std::string message_channel_suffix_;
};
}
#endif
