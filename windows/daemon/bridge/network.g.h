#ifndef PIGEON_NETWORK_G_H_
#define PIGEON_NETWORK_G_H_
#include <flutter/basic_message_channel.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/standard_message_codec.h>

#include <map>
#include <optional>
#include <ostream>
#include <string>

namespace daemon_network {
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
  friend class NetworkHostApi;
  friend class NetworkFlutterApi;
  ErrorOr() = default;
  T TakeValue() && { return std::get<T>(std::move(v_)); }

  std::variant<T, FlutterError> v_;
};

enum class NetworkKindMessage {
  kNone = 0,
  kWifi = 1,
  kCellular = 2,
  kEthernet = 3,
  kOther = 4
};

enum class NetworkReachabilityMessage {
  kOffline = 0,
  kWaiting = 1,
  kCaptive = 2,
  kDegraded = 3,
  kOnline = 4
};

class NetworkMessage {
 public:
  explicit NetworkMessage(
    const NetworkReachabilityMessage& reachability,
    int64_t transports,
    bool is_metered,
    bool is_constrained);

  explicit NetworkMessage(
    const NetworkKindMessage* kind,
    const NetworkReachabilityMessage& reachability,
    int64_t transports,
    bool is_metered,
    bool is_constrained,
    const int64_t* link_downstream_kbps);

  const NetworkKindMessage* kind() const;
  void set_kind(const NetworkKindMessage* value_arg);
  void set_kind(const NetworkKindMessage& value_arg);

  const NetworkReachabilityMessage& reachability() const;
  void set_reachability(const NetworkReachabilityMessage& value_arg);

  int64_t transports() const;
  void set_transports(int64_t value_arg);

  bool is_metered() const;
  void set_is_metered(bool value_arg);

  bool is_constrained() const;
  void set_is_constrained(bool value_arg);

  const int64_t* link_downstream_kbps() const;
  void set_link_downstream_kbps(const int64_t* value_arg);
  void set_link_downstream_kbps(int64_t value_arg);

  bool operator==(const NetworkMessage& other) const;
  bool operator!=(const NetworkMessage& other) const;
  size_t Hash() const;
  friend std::ostream& operator<<(std::ostream& os, const NetworkMessage& obj);
 private:
  static NetworkMessage FromEncodableList(const ::flutter::EncodableList& list);
  ::flutter::EncodableList ToEncodableList() const;
  friend class NetworkHostApi;
  friend class NetworkFlutterApi;
  friend class PigeonInternalCodecSerializer;
  std::optional<NetworkKindMessage> kind_;
  NetworkReachabilityMessage reachability_;
  int64_t transports_;
  bool is_metered_;
  bool is_constrained_;
  std::optional<int64_t> link_downstream_kbps_;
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

class NetworkHostApi {
 public:
  NetworkHostApi(const NetworkHostApi&) = delete;
  NetworkHostApi& operator=(const NetworkHostApi&) = delete;
  virtual ~NetworkHostApi() {}
  virtual ErrorOr<NetworkMessage> Read() = 0;
  virtual ErrorOr<std::optional<NetworkMessage>> Listen(bool is_listening) = 0;
  virtual std::optional<FlutterError> SetProbeUrl(const std::string* url) = 0;
  virtual void Revalidate(std::function<void(ErrorOr<NetworkMessage> reply)> result) = 0;
  virtual std::optional<FlutterError> Confirm() = 0;

  static const ::flutter::StandardMessageCodec& GetCodec();
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    NetworkHostApi* api);
  static void SetUp(
    ::flutter::BinaryMessenger* binary_messenger,
    NetworkHostApi* api,
    const std::string& message_channel_suffix);
  static ::flutter::EncodableValue WrapError(std::string_view error_message);
  static ::flutter::EncodableValue WrapError(const FlutterError& error);
 protected:
  NetworkHostApi() = default;
};
class NetworkFlutterApi {
 public:
  NetworkFlutterApi(::flutter::BinaryMessenger* binary_messenger);
  NetworkFlutterApi(
    ::flutter::BinaryMessenger* binary_messenger,
    const std::string& message_channel_suffix);
  static const ::flutter::StandardMessageCodec& GetCodec();
  void Changed(
    const NetworkMessage& value,
    std::function<void(void)>&& on_success,
    std::function<void(const FlutterError&)>&& on_error);
 private:
  ::flutter::BinaryMessenger* binary_messenger_;
  std::string message_channel_suffix_;
};
}
#endif
