#ifndef FLUTTER_PLUGIN_DAEMON_NETWORK_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_NETWORK_BRIDGE_H_

#include "daemon/parts/network/network_probe.h"
#include "daemon/parts/network/network_state.h"
#include "daemon/core/task_window.h"
#include "daemon/core/window_message_hub.h"

#include "daemon/core/change_notifier.h"
#include "daemon/core/network_change_watcher.h"

#include <cstdint>
#include <functional>
#include <optional>
#include <string>
#include <vector>

namespace daemon_plugin {
class NetworkBridge : public daemon_network::NetworkHostApi {
 public:
  using RevalidateReply =
      std::function<void(daemon_network::ErrorOr<NetworkMessage> reply)>;

  NetworkBridge(flutter::BinaryMessenger* messenger,
                WindowMessageHub& hub,
                TaskWindow& tasks);

  ~NetworkBridge() override;

  NetworkBridge(const NetworkBridge&) = delete;
  NetworkBridge& operator=(const NetworkBridge&) = delete;

  daemon_network::ErrorOr<NetworkMessage> Read() override;
  daemon_network::ErrorOr<std::optional<NetworkMessage>> Listen(
      bool is_listening) override;
  std::optional<daemon_network::FlutterError> SetProbeUrl(
      const std::string* url) override;
  void Revalidate(RevalidateReply result) override;
  std::optional<daemon_network::FlutterError> Confirm() override;

  void Reset();

 private:
  void Start();
  void Stop();

  std::optional<LRESULT> HandleWindowMessage(UINT message, WPARAM wparam);

  void OnMinimized();
  void OnRestored();

  void RequestRefresh();
  void ApplySystem(uint64_t generation,
                   uint64_t sequence,
                   const SystemNetwork& system);

  void ScheduleProbe(UINT delay_ms);
  void CancelScheduledProbe();
  void OnProbeDue();
  void StartProbe();
  void CancelProbe();
  void OnProbeResult(uint64_t probe, ProbeVerdict verdict);
  void ScheduleBackoff();
  void ResetBackoff();

  void AnswerRevalidations(ProbeVerdict verdict);

  NetworkMessage Current() const;
  void Publish();

  bool IsListening() const { return notifier_.is_active(); }
  bool IsProbePending() const;

  WindowMessageHub& hub_;
  TaskWindow& tasks_;
  ChangeNotifier<daemon_network::NetworkFlutterApi, NetworkMessage>
      notifier_;
  NetworkChangeWatcher watcher_;
  std::optional<int> subscription_;

  uint64_t generation_ = 0;
  uint64_t refresh_sequence_ = 0;
  uint64_t applied_sequence_ = 0;
  std::optional<SystemNetwork> system_;
  std::optional<ProbeVerdict> verdict_;

  std::optional<std::wstring> probe_url_;
  uint64_t probe_ = 0;
  bool is_probing_ = false;
  bool is_probe_deferred_ = false;
  bool is_backoff_deferred_ = false;
  UINT backoff_ms_;
  std::vector<RevalidateReply> revalidations_;
  std::optional<SystemNetwork> revalidation_system_;

  bool is_minimized_ = false;
  ULONGLONG minimized_at_ = 0;
};
}

#endif
