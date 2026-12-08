#include "daemon/parts/network/network_bridge.h"

#include <algorithm>
#include <memory>
#include <utility>

#include "daemon/core/background_work.h"
#include "daemon/core/text.h"

namespace daemon_plugin {
namespace {
constexpr UINT_PTR kProbeDueTimerId = 0xCA1EB600;
constexpr UINT_PTR kProbeBackoffTimerId = 0xCA1EB601;
constexpr UINT_PTR kProbeTimeoutTimerId = 0xCA1EB602;

constexpr UINT kPathSettleMs = 1000;
constexpr UINT kFirstBackoffMs = 1000;
constexpr UINT kLastBackoffMs = 10 * 60 * 1000;
constexpr ULONGLONG kLongBackgroundMs = 30 * 1000;

bool IsMinimized(HWND window) {
  return window != nullptr && IsIconic(window) != FALSE;
}
}

NetworkBridge::NetworkBridge(flutter::BinaryMessenger* messenger,
                             WindowMessageHub& hub,
                             TaskWindow& tasks)
    : hub_(hub),
      tasks_(tasks),
      notifier_(messenger),
      backoff_ms_(kFirstBackoffMs) {}

NetworkBridge::~NetworkBridge() {
  Stop();
  CancelProbe();
  revalidations_.clear();
}

daemon_network::ErrorOr<NetworkMessage> NetworkBridge::Read() {
  if (IsListening() && system_) {
    return Current();
  }
  const SystemNetwork system = ReadSystemNetwork();
  return NetworkMessageOf(system, ReachabilityOf(system, std::nullopt, false));
}

daemon_network::ErrorOr<std::optional<NetworkMessage>> NetworkBridge::Listen(
    bool is_listening) {
  if (is_listening == IsListening()) {
    return notifier_.snapshot();
  }
  if (is_listening) {
    Start();
  } else {
    Stop();
  }
  return notifier_.snapshot();
}

std::optional<daemon_network::FlutterError> NetworkBridge::SetProbeUrl(
    const std::string* url) {
  if (url == nullptr || url->empty()) {
    probe_url_.reset();
  } else {
    probe_url_ = WideFromUtf8(*url);
  }
  return std::nullopt;
}

void NetworkBridge::Revalidate(RevalidateReply result) {
  if (!IsListening() || !system_) {
    revalidation_system_ = ReadSystemNetwork();
  }
  const SystemNetwork& system =
      IsListening() && system_ ? *system_ : *revalidation_system_;
  if (!HasLink(system)) {
    result(IsListening() && system_
               ? Current()
               : NetworkMessageOf(system,
                                  NetworkReachabilityMessage::kOffline));
    return;
  }
  revalidations_.push_back(std::move(result));
  CancelScheduledProbe();
  StartProbe();
}

std::optional<daemon_network::FlutterError> NetworkBridge::Confirm() {
  if (!IsListening() || !system_ || !HasLink(*system_)) {
    return std::nullopt;
  }
  verdict_ = ProbeVerdict::kOnline;
  is_probe_deferred_ = false;
  CancelScheduledProbe();
  ResetBackoff();
  Publish();
  return std::nullopt;
}

void NetworkBridge::Reset() {
  Stop();
  CancelProbe();
  std::vector<RevalidateReply> revalidations;
  revalidations.swap(revalidations_);
  if (!revalidations.empty()) {
    const SystemNetwork system = ReadSystemNetwork();
    const NetworkMessage message = NetworkMessageOf(
        system, ReachabilityOf(system, std::nullopt, false));
    for (RevalidateReply& revalidation : revalidations) {
      revalidation(message);
    }
  }
  revalidation_system_.reset();
}

void NetworkBridge::Start() {
  ++generation_;
  subscription_ = hub_.Subscribe([this](UINT message, WPARAM wparam, LPARAM) {
    return HandleWindowMessage(message, wparam);
  });
  is_minimized_ = IsMinimized(hub_.Window());
  minimized_at_ = GetTickCount64();
  system_ = ReadSystemNetwork();
  verdict_.reset();
  is_probe_deferred_ = false;
  ResetBackoff();
  watcher_.Watch(tasks_.queue(), [this] { RequestRefresh(); });
  if (HasLink(*system_)) {
    ScheduleProbe(kPathSettleMs);
  }
  notifier_.Start(Current());
}

void NetworkBridge::Stop() {
  ++generation_;
  watcher_.Unwatch();
  CancelScheduledProbe();
  ResetBackoff();
  if (subscription_) {
    hub_.Unsubscribe(*subscription_);
    subscription_.reset();
  }
  system_.reset();
  verdict_.reset();
  is_probe_deferred_ = false;
  is_minimized_ = false;
  notifier_.Stop();
}

std::optional<LRESULT> NetworkBridge::HandleWindowMessage(UINT message,
                                                          WPARAM wparam) {
  if (message != WM_SIZE) {
    return std::nullopt;
  }
  if (wparam == SIZE_MINIMIZED) {
    OnMinimized();
  } else if (wparam == SIZE_RESTORED || wparam == SIZE_MAXIMIZED) {
    OnRestored();
  }
  return std::nullopt;
}

void NetworkBridge::OnMinimized() {
  if (is_minimized_) {
    return;
  }
  is_minimized_ = true;
  minimized_at_ = GetTickCount64();
  if (tasks_.IsTimerRunning(kProbeBackoffTimerId)) {
    tasks_.StopTimer(kProbeBackoffTimerId);
    is_backoff_deferred_ = true;
  }
}

void NetworkBridge::OnRestored() {
  if (!is_minimized_) {
    return;
  }
  is_minimized_ = false;
  const bool was_long_away =
      GetTickCount64() - minimized_at_ >= kLongBackgroundMs;
  const bool is_due =
      is_probe_deferred_ || is_backoff_deferred_ || was_long_away;
  is_probe_deferred_ = false;
  is_backoff_deferred_ = false;
  if (is_due && IsListening() && system_ && HasLink(*system_)) {
    CancelScheduledProbe();
    StartProbe();
    Publish();
  }
}

void NetworkBridge::RequestRefresh() {
  if (!IsListening()) {
    return;
  }
  const uint64_t generation = generation_;
  const uint64_t sequence = ++refresh_sequence_;
  const std::shared_ptr<TaskQueue> queue = tasks_.queue();
  const bool is_submitted =
      RunInBackground([this, queue, generation, sequence] {
        const SystemNetwork system = ReadSystemNetwork();
        queue->Post([this, generation, sequence, system] {
          ApplySystem(generation, sequence, system);
        });
      });
  if (!is_submitted) {
    ApplySystem(generation, sequence, ReadSystemNetwork());
  }
}

void NetworkBridge::ApplySystem(uint64_t generation,
                                uint64_t sequence,
                                const SystemNetwork& system) {
  if (generation != generation_ || !IsListening() ||
      sequence <= applied_sequence_) {
    return;
  }
  applied_sequence_ = sequence;
  const bool is_new_path = !system_ || !system_->IsSamePath(system);
  system_ = system;
  if (is_new_path) {
    verdict_.reset();
    is_probe_deferred_ = false;
    ResetBackoff();
    if (HasLink(system)) {
      ScheduleProbe(kPathSettleMs);
    } else {
      CancelScheduledProbe();
    }
  }
  Publish();
}

void NetworkBridge::ScheduleProbe(UINT delay_ms) {
  tasks_.StartOneShot(kProbeDueTimerId, delay_ms, [this] { OnProbeDue(); });
}

void NetworkBridge::CancelScheduledProbe() {
  tasks_.StopTimer(kProbeDueTimerId);
}

void NetworkBridge::OnProbeDue() {
  if (!IsListening() || !system_ || !HasLink(*system_)) {
    return;
  }
  if (is_minimized_) {
    is_probe_deferred_ = true;
    Publish();
    return;
  }
  StartProbe();
}

void NetworkBridge::StartProbe() {
  if (is_probing_) {
    return;
  }
  is_probing_ = true;
  const uint64_t probe = ++probe_;
  const bool is_custom = probe_url_.has_value();
  const std::wstring address = ProbeAddress(probe_url_, GetTickCount64());
  const std::shared_ptr<TaskQueue> queue = tasks_.queue();
  tasks_.StartOneShot(kProbeTimeoutTimerId, kProbeTimeoutMs, [this, probe] {
    OnProbeResult(probe, ProbeVerdict::kFailed);
  });
  const bool is_submitted =
      RunInBackground([this, queue, probe, address, is_custom] {
        const ProbeVerdict verdict = RunProbe(address, is_custom);
        queue->Post([this, probe, verdict] { OnProbeResult(probe, verdict); });
      });
  if (!is_submitted) {
    OnProbeResult(probe, ProbeVerdict::kInconclusive);
  }
}

void NetworkBridge::CancelProbe() {
  ++probe_;
  is_probing_ = false;
  tasks_.StopTimer(kProbeTimeoutTimerId);
}

void NetworkBridge::OnProbeResult(uint64_t probe, ProbeVerdict verdict) {
  if (probe != probe_ || !is_probing_) {
    return;
  }
  is_probing_ = false;
  tasks_.StopTimer(kProbeTimeoutTimerId);
  if (IsListening() && system_) {
    switch (verdict) {
      case ProbeVerdict::kOnline:
        verdict_ = verdict;
        ResetBackoff();
        break;
      case ProbeVerdict::kCaptive:
      case ProbeVerdict::kFailed:
        verdict_ = verdict;
        ScheduleBackoff();
        break;
      case ProbeVerdict::kInconclusive:
        verdict_.reset();
        ResetBackoff();
        break;
    }
    Publish();
  }
  AnswerRevalidations(verdict);
}

void NetworkBridge::ScheduleBackoff() {
  const UINT delay_ms = backoff_ms_;
  backoff_ms_ = (std::min)(backoff_ms_ * 2, kLastBackoffMs);
  if (is_minimized_) {
    is_backoff_deferred_ = true;
    return;
  }
  tasks_.StartOneShot(kProbeBackoffTimerId, delay_ms, [this] {
    if (!IsListening() || !system_ || !HasLink(*system_)) {
      return;
    }
    if (is_minimized_) {
      is_backoff_deferred_ = true;
      return;
    }
    StartProbe();
  });
}

void NetworkBridge::ResetBackoff() {
  tasks_.StopTimer(kProbeBackoffTimerId);
  backoff_ms_ = kFirstBackoffMs;
  is_backoff_deferred_ = false;
}

void NetworkBridge::AnswerRevalidations(ProbeVerdict verdict) {
  if (revalidations_.empty()) {
    revalidation_system_.reset();
    return;
  }
  std::vector<RevalidateReply> revalidations;
  revalidations.swap(revalidations_);
  std::optional<NetworkMessage> message;
  if (IsListening() && system_) {
    message = Current();
  } else {
    const SystemNetwork system =
        revalidation_system_ ? *revalidation_system_ : ReadSystemNetwork();
    message = NetworkMessageOf(system, ReachabilityOf(system, verdict, false));
  }
  revalidation_system_.reset();
  for (RevalidateReply& revalidation : revalidations) {
    revalidation(*message);
  }
}

bool NetworkBridge::IsProbePending() const {
  return is_probing_ || tasks_.IsTimerRunning(kProbeDueTimerId);
}

NetworkMessage NetworkBridge::Current() const {
  return NetworkMessageOf(*system_,
                          ReachabilityOf(*system_, verdict_, IsProbePending()));
}

void NetworkBridge::Publish() {
  if (IsListening() && system_) {
    notifier_.Send(Current());
  }
}
}
