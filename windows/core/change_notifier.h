#ifndef FLUTTER_PLUGIN_DAEMON_CHANGE_NOTIFIER_H_
#define FLUTTER_PLUGIN_DAEMON_CHANGE_NOTIFIER_H_

#include <flutter/binary_messenger.h>

#include <optional>
#include <utility>

namespace daemon_plugin {
template <typename FlutterApi, typename Message>
class ChangeNotifier {
 public:
  explicit ChangeNotifier(flutter::BinaryMessenger* messenger)
      : flutter_api_(messenger) {}

  ChangeNotifier(const ChangeNotifier&) = delete;
  ChangeNotifier& operator=(const ChangeNotifier&) = delete;

  bool is_active() const { return is_active_; }

  const Message* last_sent() const {
    return last_sent_ ? &*last_sent_ : nullptr;
  }

  std::optional<Message> snapshot() const { return last_sent_; }

  void Start(std::optional<Message> baseline) {
    is_active_ = true;
    last_sent_ = std::move(baseline);
  }

  void Stop() {
    is_active_ = false;
    last_sent_.reset();
  }

  void Send(const Message& next) {
    if (!is_active_ || (last_sent_ && *last_sent_ == next)) {
      return;
    }
    last_sent_ = next;
    flutter_api_.Changed(next, [] {}, [](const auto&) {});
  }

 private:
  FlutterApi flutter_api_;
  bool is_active_ = false;
  std::optional<Message> last_sent_;
};
}

#endif
