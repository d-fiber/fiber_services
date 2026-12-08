#include "daemon/identity/identity_state.h"
#include "daemon/parts/battery/battery_state.h"
#include "daemon/parts/cpu/cpu_load_meter.h"
#include "daemon/parts/cpu/cpu_state.h"
#include "daemon/parts/memory/memory_state.h"
#include "daemon/parts/network/network_probe.h"
#include "daemon/parts/network/network_state.h"
#include "daemon/parts/window/window_state.h"

#include <ws2tcpip.h>
#include <iphlpapi.h>
#include <winhttp.h>

#include <gtest/gtest.h>

#include <cstdint>
#include <functional>
#include <optional>
#include <string>
#include <vector>

#include "daemon/core/change_notifier.h"

namespace daemon_plugin {
namespace test {
namespace {
SYSTEM_POWER_STATUS PowerStatus(BYTE ac_line, BYTE flag, BYTE percent) {
  SYSTEM_POWER_STATUS status{};
  status.ACLineStatus = ac_line;
  status.BatteryFlag = flag;
  status.BatteryLifePercent = percent;
  status.SystemStatusFlag = 0;
  return status;
}

constexpr RECT kMonitor = {0, 0, 1920, 1080};

std::vector<MemoryMessage>& SentMemories() {
  static std::vector<MemoryMessage> sent;
  return sent;
}

class FakeMemoryFlutterApi {
 public:
  explicit FakeMemoryFlutterApi(flutter::BinaryMessenger*) {}

  void Changed(
      const MemoryMessage& value,
      std::function<void(void)>&& on_success,
      std::function<void(const daemon_memory::FlutterError&)>&&) {
    SentMemories().push_back(value);
    on_success();
  }
};

using MemoryNotifier = ChangeNotifier<FakeMemoryFlutterApi, MemoryMessage>;
}

TEST(BatteryFromPowerStatus, ReportsNoBatteryWithoutLevel) {
  const BatteryMessage battery =
      BatteryFromPowerStatus(PowerStatus(1, 128, 255));

  EXPECT_EQ(battery.state(), BatteryStateMessage::kNoBattery);
  EXPECT_EQ(battery.level(), nullptr);
}

TEST(BatteryFromPowerStatus, ReportsChargingWithLevel) {
  const BatteryMessage battery = BatteryFromPowerStatus(PowerStatus(1, 8, 42));

  EXPECT_EQ(battery.state(), BatteryStateMessage::kCharging);
  ASSERT_NE(battery.level(), nullptr);
  EXPECT_EQ(*battery.level(), 42);
}

TEST(BatteryFromPowerStatus, ReportsDischargingOnBattery) {
  const BatteryMessage battery = BatteryFromPowerStatus(PowerStatus(0, 1, 80));

  EXPECT_EQ(battery.state(), BatteryStateMessage::kDischarging);
}

TEST(BatteryFromPowerStatus, ReportsFullOnAcWithoutCharging) {
  const BatteryMessage battery =
      BatteryFromPowerStatus(PowerStatus(1, 1, 100));

  EXPECT_EQ(battery.state(), BatteryStateMessage::kFull);
}

TEST(BatteryFromPowerStatus, ReportsNotChargingOnAcBelowFull) {
  const BatteryMessage battery = BatteryFromPowerStatus(PowerStatus(1, 1, 80));

  EXPECT_EQ(battery.state(), BatteryStateMessage::kNotCharging);
  ASSERT_NE(battery.level(), nullptr);
  EXPECT_EQ(*battery.level(), 80);
}

TEST(BatteryFromPowerStatus, ReportsEnergySaver) {
  EXPECT_TRUE(
      BatteryFromPowerStatus(PowerStatus(0, 1, 50), true).is_power_saving());
}

TEST(BatteryFromPowerStatus, ReportsUnknownStatusAndLevel) {
  const BatteryMessage battery =
      BatteryFromPowerStatus(PowerStatus(255, 255, 255));

  EXPECT_EQ(battery.state(), BatteryStateMessage::kUnknown);
  EXPECT_EQ(battery.level(), nullptr);
}

TEST(BatteryFromPowerStatus, ReportsBatterySaver) {
  SYSTEM_POWER_STATUS status = PowerStatus(0, 1, 15);
  status.SystemStatusFlag = 1;

  EXPECT_TRUE(BatteryFromPowerStatus(status).is_power_saving());
}

TEST(IsFullscreenFrame, AcceptsBorderlessWindowCoveringMonitor) {
  EXPECT_TRUE(IsFullscreenFrame(kMonitor, kMonitor, WS_POPUP | WS_VISIBLE));
}

TEST(IsFullscreenFrame, AcceptsMaximizedWindowWithoutCaption) {
  const RECT frame = {-8, -8, 1928, 1088};

  EXPECT_TRUE(IsFullscreenFrame(frame, kMonitor,
                                WS_POPUP | WS_THICKFRAME | WS_MAXIMIZE));
}

TEST(IsFullscreenFrame, RejectsWindowWithCaption) {
  const RECT frame = {-8, -8, 1928, 1088};

  EXPECT_FALSE(IsFullscreenFrame(frame, kMonitor, WS_OVERLAPPEDWINDOW));
}

TEST(IsFullscreenFrame, RejectsBorderlessWindowSmallerThanMonitor) {
  const RECT frame = {100, 100, 900, 700};

  EXPECT_FALSE(IsFullscreenFrame(frame, kMonitor, WS_POPUP));
}

TEST(SplitVersionAtBuild, SplitsPubspecVersion) {
  const std::optional<VersionParts> parts = SplitVersionAtBuild("1.2.3+4");

  ASSERT_TRUE(parts.has_value());
  EXPECT_EQ(parts->version, "1.2.3");
  EXPECT_EQ(parts->build_number, "4");
}

TEST(SplitVersionAtBuild, KeepsPreReleaseInVersion) {
  const std::optional<VersionParts> parts =
      SplitVersionAtBuild("2.0.0-beta.1+17");

  ASSERT_TRUE(parts.has_value());
  EXPECT_EQ(parts->version, "2.0.0-beta.1");
  EXPECT_EQ(parts->build_number, "17");
}

TEST(SplitVersionAtBuild, SplitsAtFirstPlus) {
  const std::optional<VersionParts> parts = SplitVersionAtBuild("1.0.0+a+b");

  ASSERT_TRUE(parts.has_value());
  EXPECT_EQ(parts->version, "1.0.0");
  EXPECT_EQ(parts->build_number, "a+b");
}

TEST(SplitVersionAtBuild, RejectsVersionWithoutPlus) {
  EXPECT_FALSE(SplitVersionAtBuild("1.2.3").has_value());
  EXPECT_FALSE(SplitVersionAtBuild("").has_value());
}

TEST(VersionFromFixedInfo, ReadsMajorMinorBuildAndPrivatePart) {
  const VersionParts parts =
      VersionFromFixedInfo(MAKELONG(2, 1), MAKELONG(42, 3));

  EXPECT_EQ(parts.version, "1.2.3");
  EXPECT_EQ(parts.build_number, "42");
}

TEST(StringFileInfoKey, FormatsLanguageAndCodePageInHex) {
  EXPECT_EQ(StringFileInfoKey(0x0409, 1252, L"ProductName"),
            L"\\StringFileInfo\\040904e4\\ProductName");
  EXPECT_EQ(StringFileInfoKey(0x0000, 0x04b0, L"FileDescription"),
            L"\\StringFileInfo\\000004b0\\FileDescription");
}

TEST(FileStem, DropsDirectoryAndExtension) {
  EXPECT_EQ(FileStem(L"C:\\apps\\my_app.exe"), L"my_app");
  EXPECT_EQ(FileStem(L"C:\\v1.2\\tool"), L"tool");
  EXPECT_EQ(FileStem(L"C:/apps/archive.tar.exe"), L"archive.tar");
  EXPECT_EQ(FileStem(L""), L"");
}

TEST(BiosValueOrNull, TrimsValue) {
  EXPECT_EQ(BiosValueOrNull("  LENOVO \t"),
            std::optional<std::string>("LENOVO"));
}

TEST(BiosValueOrNull, RejectsBlankAndPlaceholders) {
  EXPECT_FALSE(BiosValueOrNull("   ").has_value());
  EXPECT_FALSE(BiosValueOrNull("To Be Filled By O.E.M.").has_value());
  EXPECT_FALSE(BiosValueOrNull("system manufacturer").has_value());
  EXPECT_FALSE(BiosValueOrNull("System Product Name ").has_value());
}

TEST(CpuLoadBetween, MeasuresBusyShareRoundedToHundredths) {
  EXPECT_DOUBLE_EQ(CpuLoadBetween(CpuTimes{100, 200, 100},
                                  CpuTimes{150, 300, 200}),
                   0.75);
  EXPECT_DOUBLE_EQ(CpuLoadBetween(CpuTimes{0, 0, 0}, CpuTimes{1, 2, 1}), 0.67);
}

TEST(CpuLoadBetween, ReturnsZeroWithoutElapsedTime) {
  EXPECT_DOUBLE_EQ(CpuLoadBetween(CpuTimes{10, 20, 30}, CpuTimes{10, 20, 30}),
                   0.0);
  EXPECT_DOUBLE_EQ(CpuLoadBetween(CpuTimes{10, 20, 30}, CpuTimes{5, 20, 30}),
                   0.0);
}

TEST(CpuArchitectureFromMachine, MapsImageMachines) {
  EXPECT_EQ(CpuArchitectureFromMachine(IMAGE_FILE_MACHINE_ARM64),
            CpuArchitectureMessage::kArm64);
  EXPECT_EQ(CpuArchitectureFromMachine(IMAGE_FILE_MACHINE_AMD64),
            CpuArchitectureMessage::kX64);
  EXPECT_EQ(CpuArchitectureFromMachine(IMAGE_FILE_MACHINE_I386),
            CpuArchitectureMessage::kX86);
  EXPECT_EQ(CpuArchitectureFromMachine(IMAGE_FILE_MACHINE_ARMNT),
            CpuArchitectureMessage::kArm);
  EXPECT_EQ(CpuArchitectureFromMachine(IMAGE_FILE_MACHINE_UNKNOWN),
            CpuArchitectureMessage::kOther);
}

TEST(CpuLoadMeter, AnswersNullUntilASecondHasPassed) {
  CpuLoadMeter meter;

  EXPECT_FALSE(meter.SampleAt(CpuTimes{100, 200, 100}, 10000).has_value());
  EXPECT_FALSE(meter.SampleAt(CpuTimes{120, 240, 120}, 10500).has_value());

  const std::optional<double> load =
      meter.SampleAt(CpuTimes{150, 300, 200}, 11000);
  ASSERT_TRUE(load.has_value());
  EXPECT_DOUBLE_EQ(*load, 0.75);
}

TEST(CpuLoadMeter, KeepsTheLastLoadWithinASecond) {
  CpuLoadMeter meter;
  meter.SampleAt(CpuTimes{100, 200, 100}, 0);
  meter.SampleAt(CpuTimes{150, 300, 200}, 1000);

  const std::optional<double> load =
      meter.SampleAt(CpuTimes{150, 300, 200}, 1200);
  ASSERT_TRUE(load.has_value());
  EXPECT_DOUBLE_EQ(*load, 0.75);
}

TEST(CpuLoadMeter, AnswersNullWhenTheReadFails) {
  CpuLoadMeter meter;

  EXPECT_FALSE(meter.SampleAt(std::nullopt, 0).has_value());
}

TEST(ProbeAddress, UsesTheDefaultWithoutCustomUrl) {
  EXPECT_EQ(ProbeAddress(std::nullopt, 7),
            L"http://www.msftconnecttest.com/connecttest.txt");
}

TEST(ProbeAddress, AddsAUniqueQueryToCustomUrls) {
  EXPECT_EQ(ProbeAddress(std::wstring(L"https://a.test/204"), 7),
            L"https://a.test/204?_probe=7");
  EXPECT_EQ(ProbeAddress(std::wstring(L"https://a.test/204?x=1#top"), 8),
            L"https://a.test/204?x=1&_probe=8");
}

TEST(VerdictOfResponse, AcceptsTheExpectedAnswers) {
  EXPECT_EQ(VerdictOfResponse(200, "Microsoft Connect Test", false),
            ProbeVerdict::kOnline);
  EXPECT_EQ(VerdictOfResponse(204, "", true), ProbeVerdict::kOnline);
  EXPECT_EQ(VerdictOfResponse(200, "", true), ProbeVerdict::kOnline);
}

TEST(VerdictOfResponse, ReadsRedirectsAndOtherPagesAsCaptive) {
  EXPECT_EQ(VerdictOfResponse(302, "", false), ProbeVerdict::kCaptive);
  EXPECT_EQ(VerdictOfResponse(200, "<html>login</html>", false),
            ProbeVerdict::kCaptive);
  EXPECT_EQ(VerdictOfResponse(200, "<html>login</html>", true),
            ProbeVerdict::kCaptive);
  EXPECT_EQ(VerdictOfResponse(511, "", true), ProbeVerdict::kCaptive);
}

TEST(VerdictOfResponse, TrustsTheSystemOnServerErrors) {
  EXPECT_EQ(VerdictOfResponse(500, "", true), ProbeVerdict::kInconclusive);
}

TEST(VerdictOfError, SeparatesNetworkFailuresFromTlsErrors) {
  EXPECT_EQ(VerdictOfError(ERROR_WINHTTP_TIMEOUT), ProbeVerdict::kFailed);
  EXPECT_EQ(VerdictOfError(ERROR_WINHTTP_NAME_NOT_RESOLVED),
            ProbeVerdict::kFailed);
  EXPECT_EQ(VerdictOfError(ERROR_WINHTTP_SECURE_FAILURE),
            ProbeVerdict::kInconclusive);
}

TEST(TransportOfInterfaceType, MapsAdapterTypes) {
  EXPECT_EQ(TransportOfInterfaceType(IF_TYPE_IEEE80211), kTransportWifi);
  EXPECT_EQ(TransportOfInterfaceType(IF_TYPE_ETHERNET_CSMACD),
            kTransportEthernet);
  EXPECT_EQ(TransportOfInterfaceType(IF_TYPE_WWANPP), kTransportCellular);
  EXPECT_EQ(TransportOfInterfaceType(IF_TYPE_WWANPP2), kTransportCellular);
  EXPECT_EQ(TransportOfInterfaceType(IF_TYPE_TUNNEL), kTransportVpn);
  EXPECT_EQ(TransportOfInterfaceType(IF_TYPE_PPP), kTransportVpn);
  EXPECT_EQ(TransportOfInterfaceType(IF_TYPE_OTHER), kTransportOther);
}

TEST(ReachabilityOf, IsOfflineWithoutLink) {
  SystemNetwork network;
  network.level = ConnectivityLevel::kNone;
  network.has_route = true;

  EXPECT_EQ(ReachabilityOf(network, ProbeVerdict::kOnline, false),
            NetworkReachabilityMessage::kOffline);
}

TEST(ReachabilityOf, IsOptimisticUntilTheProbeAnswers) {
  SystemNetwork network;
  network.has_route = true;

  EXPECT_EQ(ReachabilityOf(network, std::nullopt, true),
            NetworkReachabilityMessage::kOnline);
  EXPECT_EQ(ReachabilityOf(network, ProbeVerdict::kFailed, false),
            NetworkReachabilityMessage::kDegraded);
  EXPECT_EQ(ReachabilityOf(network, ProbeVerdict::kInconclusive, false),
            NetworkReachabilityMessage::kOnline);
}

TEST(ReachabilityOf, WaitsOnLocalAccessOnlyWhileAProbeIsPending) {
  SystemNetwork network;
  network.has_route = true;
  network.level = ConnectivityLevel::kLocal;

  EXPECT_EQ(ReachabilityOf(network, std::nullopt, true),
            NetworkReachabilityMessage::kWaiting);
  EXPECT_EQ(ReachabilityOf(network, std::nullopt, false),
            NetworkReachabilityMessage::kDegraded);
  EXPECT_EQ(ReachabilityOf(network, ProbeVerdict::kOnline, false),
            NetworkReachabilityMessage::kOnline);
}

TEST(ReachabilityOf, ReportsTheCaptivePortalOfTheSystem) {
  SystemNetwork network;
  network.level = ConnectivityLevel::kCaptive;

  EXPECT_EQ(ReachabilityOf(network, std::nullopt, false),
            NetworkReachabilityMessage::kCaptive);
  EXPECT_EQ(ReachabilityOf(network, ProbeVerdict::kOnline, false),
            NetworkReachabilityMessage::kOnline);
}

TEST(NetworkMessageOf, ClearsTransportsWhileOffline) {
  SystemNetwork network;
  network.transports = kTransportWifi;

  EXPECT_EQ(NetworkMessageOf(network, NetworkReachabilityMessage::kOffline)
                .transports(),
            0);
  EXPECT_EQ(NetworkMessageOf(network, NetworkReachabilityMessage::kOnline)
                .transports(),
            kTransportWifi);
  EXPECT_EQ(NetworkMessageOf(network, NetworkReachabilityMessage::kOnline)
                .kind(),
            nullptr);
}

TEST(ChangeNotifier, DoesNotSendTheBaseline) {
  SentMemories().clear();
  MemoryNotifier notifier(nullptr);

  notifier.Start(MemoryMessage(1));
  notifier.Send(MemoryMessage(1));

  EXPECT_TRUE(notifier.is_active());
  EXPECT_TRUE(SentMemories().empty());
}

TEST(ChangeNotifier, SendsOnlyWhatDiffersFromTheLastSent) {
  SentMemories().clear();
  MemoryNotifier notifier(nullptr);

  notifier.Start(MemoryMessage(1));
  notifier.Send(MemoryMessage(2));
  notifier.Send(MemoryMessage(2));
  notifier.Send(MemoryMessage(1));

  ASSERT_EQ(SentMemories().size(), 2u);
  EXPECT_EQ(SentMemories()[0], MemoryMessage(2));
  EXPECT_EQ(SentMemories()[1], MemoryMessage(1));
  ASSERT_NE(notifier.last_sent(), nullptr);
  EXPECT_EQ(*notifier.last_sent(), MemoryMessage(1));
}

TEST(ChangeNotifier, SendsTheFirstValueAfterAMissingBaseline) {
  SentMemories().clear();
  MemoryNotifier notifier(nullptr);

  notifier.Start(std::nullopt);
  notifier.Send(MemoryMessage(2));

  ASSERT_EQ(SentMemories().size(), 1u);
  EXPECT_EQ(SentMemories()[0], MemoryMessage(2));
}

TEST(ChangeNotifier, SendsNothingWhileStopped) {
  SentMemories().clear();
  MemoryNotifier notifier(nullptr);

  notifier.Send(MemoryMessage(2));
  notifier.Start(MemoryMessage(1));
  notifier.Stop();
  notifier.Send(MemoryMessage(2));

  EXPECT_FALSE(notifier.is_active());
  EXPECT_EQ(notifier.last_sent(), nullptr);
  EXPECT_TRUE(SentMemories().empty());
}
}
}
