#include <flutter_linux/flutter_linux.h>
#include <gtest/gtest.h>

#include <cstdint>

#include "daemon/identity/device_info.h"
#include "daemon/daemon_plugin.h"
#include "daemon/parts/battery/battery_bridge.h"
#include "daemon/parts/cpu/cpu_bridge.h"
#include "daemon/parts/memory/memory_bridge.h"
#include "daemon/parts/network/network_reachability.h"
#include "daemon/parts/network/probe_rules.h"
#include "daemon/parts/region/region_bridge.h"

namespace daemon_plugin {
namespace test {
TEST(BatteryState, MapsTheUPowerStates) {
  EXPECT_EQ(daemon_battery_state_from_upower(TRUE, 1),
            DAEMON_BATTERY_STATE_MESSAGE_CHARGING);
  EXPECT_EQ(daemon_battery_state_from_upower(TRUE, 2),
            DAEMON_BATTERY_STATE_MESSAGE_DISCHARGING);
  EXPECT_EQ(daemon_battery_state_from_upower(TRUE, 4),
            DAEMON_BATTERY_STATE_MESSAGE_FULL);
  EXPECT_EQ(daemon_battery_state_from_upower(TRUE, 5),
            DAEMON_BATTERY_STATE_MESSAGE_NOT_CHARGING);
  EXPECT_EQ(daemon_battery_state_from_upower(TRUE, 6),
            DAEMON_BATTERY_STATE_MESSAGE_DISCHARGING);
  EXPECT_EQ(daemon_battery_state_from_upower(TRUE, 0),
            DAEMON_BATTERY_STATE_MESSAGE_UNKNOWN);
}

TEST(BatteryState, IsNoBatteryWhenNoneIsPresent) {
  EXPECT_EQ(daemon_battery_state_from_upower(FALSE, 2),
            DAEMON_BATTERY_STATE_MESSAGE_NO_BATTERY);
}

TEST(BatteryLevel, RoundsAndClampsThePercentage) {
  EXPECT_EQ(daemon_battery_level_from_percentage(42.6), 43);
  EXPECT_EQ(daemon_battery_level_from_percentage(-3.0), 0);
  EXPECT_EQ(daemon_battery_level_from_percentage(100.4), 100);
}

TEST(JsonStringMember, ReadsTheMembersOfTheFlutterVersionFile) {
  const gchar* json =
      R"({"app_name":"example","version":"1.2.3","build_number":"45",)"
      R"("package_name":"caleb_example"})";
  g_autofree gchar* name = daemon_json_string_member(json, "app_name");
  g_autofree gchar* version = daemon_json_string_member(json, "version");
  g_autofree gchar* package =
      daemon_json_string_member(json, "package_name");
  EXPECT_STREQ(name, "example");
  EXPECT_STREQ(version, "1.2.3");
  EXPECT_STREQ(package, "caleb_example");
}

TEST(JsonStringMember, UnescapesTheValue) {
  const gchar* json =
      R"({ "name" : "a\"b\\c\/d\né😀" })";
  g_autofree gchar* name = daemon_json_string_member(json, "name");
  EXPECT_STREQ(name, "a\"b\\c/d\n\xC3\xA9\xF0\x9F\x98\x80");
}

TEST(JsonStringMember, ReplacesALoneSurrogateAndANullCharacter) {
  g_autofree gchar* name = daemon_json_string_member(
      R"({"name":"\ud83dx\u0000"})", "name");
  EXPECT_STREQ(name, "\xEF\xBF\xBDx\xEF\xBF\xBD");
}

TEST(JsonStringMember, SkipsTheOtherValues) {
  const gchar* json =
      R"({"n":12.5e3,"b":true,"z":null,"o":{"name":"inner","l":["}"]},)"
      R"("s":"x,}","name":"outer"})";
  g_autofree gchar* name = daemon_json_string_member(json, "name");
  EXPECT_STREQ(name, "outer");
}

TEST(JsonStringMember, IsNullForAMissingOrNonStringOrMalformedMember) {
  g_autofree gchar* missing =
      daemon_json_string_member(R"({"version":"1"})", "name");
  g_autofree gchar* number =
      daemon_json_string_member(R"({"name":1})", "name");
  g_autofree gchar* unterminated =
      daemon_json_string_member(R"({"name":"abc)", "name");
  g_autofree gchar* bad_escape =
      daemon_json_string_member(R"({"name":"a\qb"})", "name");
  g_autofree gchar* not_object =
      daemon_json_string_member(R"(["name","x"])", "name");
  g_autofree gchar* empty_object =
      daemon_json_string_member("{}", "name");
  EXPECT_EQ(missing, nullptr);
  EXPECT_EQ(number, nullptr);
  EXPECT_EQ(unterminated, nullptr);
  EXPECT_EQ(bad_escape, nullptr);
  EXPECT_EQ(not_object, nullptr);
  EXPECT_EQ(empty_object, nullptr);
  EXPECT_EQ(daemon_json_string_member(nullptr, "name"), nullptr);
}

TEST(AppMessage, ReadsTheFlutterVersionFile) {
  g_autoptr(DaemonIdentityAppMessage) app =
      daemon_app_message_from_version_json(
          R"({"app_name":"example","version":"1.2.3","build_number":"45",)"
          R"("package_name":"caleb_example"})",
          "runner");
  EXPECT_STREQ(daemon_identity_app_message_get_name(app), "example");
  EXPECT_STREQ(daemon_identity_app_message_get_package_name(app),
               "caleb_example");
  EXPECT_STREQ(daemon_identity_app_message_get_version(app), "1.2.3");
  EXPECT_STREQ(daemon_identity_app_message_get_build_number(app), "45");
}

TEST(AppMessage, FallsBackToTheExecutableName) {
  g_autoptr(DaemonIdentityAppMessage) app =
      daemon_app_message_from_version_json(nullptr, "runner");
  EXPECT_STREQ(daemon_identity_app_message_get_name(app), "runner");
  EXPECT_STREQ(daemon_identity_app_message_get_package_name(app), "runner");
  EXPECT_STREQ(daemon_identity_app_message_get_version(app), "");
  EXPECT_STREQ(daemon_identity_app_message_get_build_number(app), "");
}

TEST(OsRelease, ReadsQuotedAndUnquotedValues) {
  const gchar* contents =
      "# comment\n"
      "NAME=\"Ubuntu\"\n"
      "VERSION=\"24.04 LTS (Noble Numbat)\"\n"
      "ID=ubuntu\n"
      "VERSION_ID='24.04'\n"
      "PRETTY_NAME=\"Say \\\"hi\\\"\"\n";
  g_autofree gchar* name = daemon_os_release_value(contents, "NAME");
  g_autofree gchar* version_id =
      daemon_os_release_value(contents, "VERSION_ID");
  g_autofree gchar* id = daemon_os_release_value(contents, "ID");
  g_autofree gchar* pretty =
      daemon_os_release_value(contents, "PRETTY_NAME");
  EXPECT_STREQ(name, "Ubuntu");
  EXPECT_STREQ(version_id, "24.04");
  EXPECT_STREQ(id, "ubuntu");
  EXPECT_STREQ(pretty, "Say \"hi\"");
}

TEST(OsRelease, IsNullForAMissingOrEmptyValue) {
  const gchar* contents =
      "NAME=\"Arch Linux\"\nBUILD_ID=rolling\nVARIANT=\"\"\n";
  g_autofree gchar* version_id =
      daemon_os_release_value(contents, "VERSION_ID");
  g_autofree gchar* variant =
      daemon_os_release_value(contents, "VARIANT");
  EXPECT_EQ(version_id, nullptr);
  EXPECT_EQ(variant, nullptr);
  EXPECT_EQ(daemon_os_release_value(nullptr, "NAME"), nullptr);
}

TEST(Memory, ReadsTheTotalAndAvailableMemory) {
  const gchar* meminfo =
      "MemTotal:       16000000 kB\n"
      "MemFree:         1000000 kB\n"
      "MemAvailable:    8000000 kB\n";
  g_autoptr(DaemonMemoryMemoryMessage) memory =
      daemon_memory_message_from_proc(meminfo, nullptr);
  ASSERT_NE(memory, nullptr);
  EXPECT_EQ(daemon_memory_memory_message_get_total_bytes(memory),
            INT64_C(16000000) * 1024);
  ASSERT_NE(daemon_memory_memory_message_get_available_bytes(memory), nullptr);
  EXPECT_EQ(*daemon_memory_memory_message_get_available_bytes(memory),
            INT64_C(78) * 100 * 1024 * 1024);
  EXPECT_EQ(daemon_memory_memory_message_get_pressure(memory), nullptr);
  EXPECT_EQ(daemon_memory_message_from_proc("MemFree: 1 kB\n", nullptr),
            nullptr);
}

TEST(Memory, ReadsThePressureOfThePsiFile) {
  const gchar* meminfo =
      "MemTotal:       16000000 kB\n"
      "MemAvailable:    8000000 kB\n";
  const gchar* psi =
      "some avg10=12.50 avg60=3.00 avg300=1.00 total=100\n"
      "full avg10=1.00 avg60=0.50 avg300=0.10 total=20\n";
  g_autoptr(DaemonMemoryMemoryMessage) memory =
      daemon_memory_message_from_proc(meminfo, psi);
  ASSERT_NE(memory, nullptr);
  ASSERT_NE(daemon_memory_memory_message_get_pressure(memory), nullptr);
  EXPECT_EQ(*daemon_memory_memory_message_get_pressure(memory),
            DAEMON_MEMORY_PRESSURE_MESSAGE_WARNING);
}

TEST(MemoryPressure, MapsTheTenSecondAverages) {
  DaemonMemoryMemoryPressureMessage pressure =
      DAEMON_MEMORY_PRESSURE_MESSAGE_NORMAL;
  EXPECT_TRUE(daemon_memory_pressure_from_psi(
      "some avg10=0.00 avg60=0.00 avg300=0.00 total=0\n"
      "full avg10=0.00 avg60=0.00 avg300=0.00 total=0\n",
      &pressure));
  EXPECT_EQ(pressure, DAEMON_MEMORY_PRESSURE_MESSAGE_NORMAL);
  EXPECT_TRUE(daemon_memory_pressure_from_psi(
      "some avg10=40.00 avg60=0.00 avg300=0.00 total=0\n"
      "full avg10=5.01 avg60=0.00 avg300=0.00 total=0\n",
      &pressure));
  EXPECT_EQ(pressure, DAEMON_MEMORY_PRESSURE_MESSAGE_CRITICAL);
  EXPECT_TRUE(daemon_memory_pressure_from_psi(
      "some avg10=10.00 avg60=0.00 avg300=0.00 total=0\n", &pressure));
  EXPECT_EQ(pressure, DAEMON_MEMORY_PRESSURE_MESSAGE_NORMAL);
}

TEST(MemoryPressure, IsAbsentWithoutPsi) {
  DaemonMemoryMemoryPressureMessage pressure =
      DAEMON_MEMORY_PRESSURE_MESSAGE_NORMAL;
  EXPECT_FALSE(daemon_memory_pressure_from_psi(nullptr, &pressure));
  EXPECT_FALSE(daemon_memory_pressure_from_psi("", &pressure));
  EXPECT_FALSE(daemon_memory_pressure_from_psi("some total=0\n", &pressure));
}

TEST(CpuLoad, IsTheBusyShareBetweenTwoSamples) {
  DaemonCpuTimes previous = {100, 1000};
  DaemonCpuTimes current = {150, 1100};
  double load = -1;
  EXPECT_TRUE(daemon_cpu_load_between(&previous, &current, &load));
  EXPECT_DOUBLE_EQ(load, 0.5);
  EXPECT_FALSE(daemon_cpu_load_between(nullptr, &current, &load));
  EXPECT_FALSE(daemon_cpu_load_between(&current, &previous, &load));
}

TEST(CpuWindow, HasNoLoadOnTheFirstSample) {
  DaemonCpuWindow window = {};
  DaemonCpuTimes first = {100, 1000};
  daemon_cpu_window_advance(&window, &first, 0);
  EXPECT_FALSE(window.has_load);
}

TEST(CpuWindow, WaitsOneSecondBetweenSamples) {
  DaemonCpuWindow window = {};
  DaemonCpuTimes first = {100, 1000};
  DaemonCpuTimes early = {200, 1100};
  DaemonCpuTimes late = {125, 1100};
  daemon_cpu_window_advance(&window, &first, 0);
  daemon_cpu_window_advance(&window, &early, G_USEC_PER_SEC / 2);
  EXPECT_FALSE(window.has_load);
  daemon_cpu_window_advance(&window, &late, G_USEC_PER_SEC);
  ASSERT_TRUE(window.has_load);
  EXPECT_DOUBLE_EQ(window.load, 0.25);
}

TEST(CpuWindow, HasNoLoadWhenTheSampleFails) {
  DaemonCpuWindow window = {};
  DaemonCpuTimes first = {100, 1000};
  DaemonCpuTimes second = {150, 1100};
  daemon_cpu_window_advance(&window, &first, 0);
  daemon_cpu_window_advance(&window, &second, 2 * G_USEC_PER_SEC);
  ASSERT_TRUE(window.has_load);
  daemon_cpu_window_advance(&window, nullptr, 4 * G_USEC_PER_SEC);
  EXPECT_FALSE(window.has_load);
}

static DaemonNetworkEvidence online_evidence() {
  DaemonNetworkEvidence evidence;
  evidence.is_available = TRUE;
  evidence.system_connectivity = G_NETWORK_CONNECTIVITY_FULL;
  evidence.is_checked_by_network_manager = FALSE;
  evidence.network_manager_connectivity =
      DAEMON_NETWORK_MANAGER_CONNECTIVITY_UNKNOWN;
  evidence.probe_verdict = DAEMON_PROBE_VERDICT_NONE;
  evidence.is_confirmed = FALSE;
  return evidence;
}

TEST(NetworkReachability, IsOnlineForANewLinkBeforeAnyCheck) {
  DaemonNetworkEvidence evidence = online_evidence();
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE);
  evidence.system_connectivity = G_NETWORK_CONNECTIVITY_LOCAL;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE);
}

TEST(NetworkReachability, IsOfflineWithoutALink) {
  DaemonNetworkEvidence evidence = online_evidence();
  evidence.is_available = FALSE;
  evidence.probe_verdict = DAEMON_PROBE_VERDICT_ONLINE;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_OFFLINE);
}

TEST(NetworkReachability, FollowsTheProbe) {
  DaemonNetworkEvidence evidence = online_evidence();
  evidence.probe_verdict = DAEMON_PROBE_VERDICT_CAPTIVE;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_CAPTIVE);
  evidence.probe_verdict = DAEMON_PROBE_VERDICT_FAILED;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_DEGRADED);
  evidence.is_confirmed = TRUE;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE);
}

TEST(NetworkReachability, FollowsTheSystemPortalAndLimitedStates) {
  DaemonNetworkEvidence evidence = online_evidence();
  evidence.system_connectivity = G_NETWORK_CONNECTIVITY_PORTAL;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_CAPTIVE);
  evidence.system_connectivity = G_NETWORK_CONNECTIVITY_LIMITED;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_DEGRADED);
  evidence.probe_verdict = DAEMON_PROBE_VERDICT_ONLINE;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE);
}

TEST(NetworkReachability, TrustsTheChecksOfNetworkManager) {
  DaemonNetworkEvidence evidence = online_evidence();
  evidence.is_checked_by_network_manager = TRUE;
  evidence.probe_verdict = DAEMON_PROBE_VERDICT_FAILED;
  evidence.network_manager_connectivity =
      DAEMON_NETWORK_MANAGER_CONNECTIVITY_FULL;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE);
  evidence.network_manager_connectivity =
      DAEMON_NETWORK_MANAGER_CONNECTIVITY_PORTAL;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_CAPTIVE);
  evidence.network_manager_connectivity =
      DAEMON_NETWORK_MANAGER_CONNECTIVITY_LIMITED;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_DEGRADED);
  evidence.is_confirmed = TRUE;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE);
  evidence.network_manager_connectivity =
      DAEMON_NETWORK_MANAGER_CONNECTIVITY_NONE;
  EXPECT_EQ(daemon_network_reachability(&evidence),
            DAEMON_NETWORK_REACHABILITY_MESSAGE_OFFLINE);
}

TEST(NetworkManagerTrust, NeedsAnEnabledCheckWithAResult) {
  EXPECT_TRUE(daemon_network_manager_is_trusted(TRUE, TRUE, 4));
  EXPECT_TRUE(daemon_network_manager_is_trusted(TRUE, TRUE, 1));
  EXPECT_FALSE(daemon_network_manager_is_trusted(TRUE, TRUE, 0));
  EXPECT_FALSE(daemon_network_manager_is_trusted(FALSE, TRUE, 4));
  EXPECT_FALSE(daemon_network_manager_is_trusted(TRUE, FALSE, 4));
  EXPECT_FALSE(daemon_network_manager_is_trusted(TRUE, TRUE, 9));
}

TEST(NetworkTransports, MapsThePrimaryConnectionType) {
  EXPECT_EQ(daemon_network_transports_from_connection_type("802-11-wireless"),
            1);
  EXPECT_EQ(daemon_network_transports_from_connection_type("gsm"), 2);
  EXPECT_EQ(daemon_network_transports_from_connection_type("cdma"), 2);
  EXPECT_EQ(daemon_network_transports_from_connection_type("802-3-ethernet"),
            4);
  EXPECT_EQ(daemon_network_transports_from_connection_type("vpn"), 8);
  EXPECT_EQ(daemon_network_transports_from_connection_type("wireguard"), 8);
  EXPECT_EQ(daemon_network_transports_from_connection_type("bluetooth"), 16);
  EXPECT_EQ(daemon_network_transports_from_connection_type(""), 0);
  EXPECT_EQ(daemon_network_transports_from_connection_type(nullptr), 0);
}

TEST(ProbeTarget, UsesTheGnomeCheckByDefault) {
  g_autoptr(DaemonProbeTarget) target = daemon_probe_target_new(nullptr, 7);
  ASSERT_NE(target, nullptr);
  EXPECT_FALSE(target->is_secure);
  EXPECT_EQ(target->default_port, 80);
  EXPECT_STREQ(target->authority, "nmcheck.gnome.org");
  EXPECT_STREQ(target->path, "/check_network_status.txt");
  EXPECT_STREQ(target->expected_body, "NetworkManager is online");
}

TEST(ProbeTarget, AddsAUniqueQueryToACustomUrl) {
  g_autoptr(DaemonProbeTarget) plain =
      daemon_probe_target_new("http://example.com/generate_204", 42);
  ASSERT_NE(plain, nullptr);
  EXPECT_STREQ(plain->authority, "example.com");
  EXPECT_STREQ(plain->path, "/generate_204?_probe=42");
  EXPECT_EQ(plain->expected_body, nullptr);
  g_autoptr(DaemonProbeTarget) query = daemon_probe_target_new(
      "HTTPS://user@example.com:8443?a=b#part", 5);
  ASSERT_NE(query, nullptr);
  EXPECT_TRUE(query->is_secure);
  EXPECT_EQ(query->default_port, 443);
  EXPECT_STREQ(query->authority, "example.com:8443");
  EXPECT_STREQ(query->path, "/?a=b&_probe=5");
  g_autoptr(DaemonProbeTarget) bare =
      daemon_probe_target_new("http://[::1]", 1);
  ASSERT_NE(bare, nullptr);
  EXPECT_STREQ(bare->authority, "[::1]");
  EXPECT_STREQ(bare->path, "/?_probe=1");
}

TEST(ProbeTarget, RefusesAnUnusableUrl) {
  EXPECT_EQ(daemon_probe_target_new("ftp://example.com/", 1), nullptr);
  EXPECT_EQ(daemon_probe_target_new("http:///path", 1), nullptr);
  EXPECT_EQ(daemon_probe_target_new("http://exa mple.com/", 1), nullptr);
  EXPECT_EQ(daemon_probe_target_new("http://example.com/\r\nX: y", 1),
            nullptr);
}

TEST(ProbeRequest, IsAnUncachedGetWithoutCookies) {
  g_autoptr(DaemonProbeTarget) target =
      daemon_probe_target_new("http://example.com:8080/check", 3);
  g_autofree gchar* request = daemon_probe_request(target);
  EXPECT_STREQ(request,
               "GET /check?_probe=3 HTTP/1.0\r\n"
               "Host: example.com:8080\r\n"
               "Accept: */*\r\n"
               "Cache-Control: no-cache\r\n"
               "Pragma: no-cache\r\n"
               "Connection: close\r\n"
               "\r\n");
}

TEST(ProbeVerdict, ReadsTheDefaultCheck) {
  const gchar* expected = "NetworkManager is online";
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.1 200 OK\r\nX: y\r\n\r\nNetworkManager is online\n",
                expected),
            DAEMON_PROBE_VERDICT_ONLINE);
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.1 200 OK\r\n\r\n<html>Log in</html>", expected),
            DAEMON_PROBE_VERDICT_CAPTIVE);
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.0 302 Found\r\nLocation: http://portal/\r\n\r\n",
                expected),
            DAEMON_PROBE_VERDICT_CAPTIVE);
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.1 511 Network Authentication Required\r\n\r\n",
                expected),
            DAEMON_PROBE_VERDICT_CAPTIVE);
}

TEST(ProbeVerdict, ReadsACustomCheck) {
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.1 204 No Content\r\n\r\n", nullptr),
            DAEMON_PROBE_VERDICT_ONLINE);
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n", nullptr),
            DAEMON_PROBE_VERDICT_ONLINE);
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.1 200 OK\r\n\r\nhello", nullptr),
            DAEMON_PROBE_VERDICT_CAPTIVE);
  EXPECT_EQ(daemon_probe_verdict_from_response(
                "HTTP/1.1 503 Service Unavailable\r\n\r\n", nullptr),
            DAEMON_PROBE_VERDICT_ONLINE);
}

TEST(ProbeVerdict, FailsWithoutAnHttpAnswer) {
  EXPECT_EQ(daemon_probe_verdict_from_response("", nullptr),
            DAEMON_PROBE_VERDICT_FAILED);
  EXPECT_EQ(daemon_probe_verdict_from_response(nullptr, nullptr),
            DAEMON_PROBE_VERDICT_FAILED);
  EXPECT_EQ(daemon_probe_verdict_from_response("SSH-2.0-OpenSSH", nullptr),
            DAEMON_PROBE_VERDICT_FAILED);
  EXPECT_EQ(daemon_probe_verdict_from_response("HTTP/1.1 ok", nullptr),
            DAEMON_PROBE_VERDICT_FAILED);
}

TEST(ProbeVerdict, TrustsThePathOnATlsError) {
  g_autoptr(GError) tls = g_error_new_literal(
      G_TLS_ERROR, G_TLS_ERROR_BAD_CERTIFICATE, "bad certificate");
  g_autoptr(GError) refused = g_error_new_literal(
      G_IO_ERROR, G_IO_ERROR_CONNECTION_REFUSED, "refused");
  g_autoptr(GError) timeout =
      g_error_new_literal(G_IO_ERROR, G_IO_ERROR_CANCELLED, "timed out");
  EXPECT_EQ(daemon_probe_verdict_from_error(tls), DAEMON_PROBE_VERDICT_NONE);
  EXPECT_EQ(daemon_probe_verdict_from_error(refused),
            DAEMON_PROBE_VERDICT_FAILED);
  EXPECT_EQ(daemon_probe_verdict_from_error(timeout),
            DAEMON_PROBE_VERDICT_FAILED);
}

TEST(ProbeBackoff, DoublesFromOneSecondToTenMinutes) {
  EXPECT_EQ(daemon_probe_backoff_seconds(0), 1u);
  EXPECT_EQ(daemon_probe_backoff_seconds(1), 2u);
  EXPECT_EQ(daemon_probe_backoff_seconds(2), 4u);
  EXPECT_EQ(daemon_probe_backoff_seconds(9), 512u);
  EXPECT_EQ(daemon_probe_backoff_seconds(10), 600u);
  EXPECT_EQ(daemon_probe_backoff_seconds(64), 600u);
}

TEST(Region, ReadsTheTimeZoneOfTheZoneInfoPath) {
  g_autofree gchar* absolute =
      daemon_time_zone_from_path("/usr/share/zoneinfo/Europe/Paris");
  g_autofree gchar* relative = daemon_time_zone_from_path(
      "../usr/share/zoneinfo/America/New_York");
  g_autofree gchar* posix =
      daemon_time_zone_from_path("/usr/share/zoneinfo/posix/Asia/Tokyo");
  g_autofree gchar* other = daemon_time_zone_from_path("/etc/foo");
  EXPECT_STREQ(absolute, "Europe/Paris");
  EXPECT_STREQ(relative, "America/New_York");
  EXPECT_STREQ(posix, "Asia/Tokyo");
  EXPECT_EQ(other, nullptr);
}
}
}
