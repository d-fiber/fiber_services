cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "fiber_services")
project(${PROJECT_NAME} LANGUAGES CXX)

set(PLUGIN_NAME "fiber_services_plugin")

list(APPEND PLUGIN_SOURCES
  "blackbox/blackbox_plugin.cc"
  "blackbox/crash_file.cc"
  "blackbox/bridge/crash.g.cc"
  "daemon/daemon_plugin.cc"
  "daemon/core/dbus_service.cc"
  "daemon/core/file_text.cc"
  "daemon/identity/device_info.cc"
  "daemon/identity/identity_bridge.cc"
  "daemon/parts/network/network_bridge.cc"
  "daemon/parts/network/internet_probe.cc"
  "daemon/parts/network/network_reachability.cc"
  "daemon/parts/network/probe_rules.cc"
  "daemon/parts/battery/battery_bridge.cc"
  "daemon/parts/window/window_bridge.cc"
  "daemon/parts/storage/storage_bridge.cc"
  "daemon/parts/storage/storage_state.cc"
  "daemon/parts/memory/memory_bridge.cc"
  "daemon/parts/region/region_bridge.cc"
  "daemon/parts/cpu/cpu_bridge.cc"
  "daemon/events/power_events/power_events_bridge.cc"
  "daemon/bridge/network.g.cc"
  "daemon/bridge/battery.g.cc"
  "daemon/bridge/window.g.cc"
  "daemon/bridge/storage.g.cc"
  "daemon/bridge/identity.g.cc"
  "daemon/bridge/lifecycle.g.cc"
  "daemon/bridge/memory.g.cc"
  "daemon/bridge/region.g.cc"
  "daemon/bridge/cpu.g.cc"
  "daemon/bridge/power_events.g.cc"
)

add_library(${PLUGIN_NAME} SHARED
  "fiber_services_plugin.cc"
  ${PLUGIN_SOURCES}
)

apply_standard_settings(${PLUGIN_NAME})

set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_include_directories(${PLUGIN_NAME} PRIVATE
  "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter)
target_link_libraries(${PLUGIN_NAME} PRIVATE PkgConfig::GTK)

set(fiber_services_bundled_libraries
  ""
  PARENT_SCOPE
)

if (${include_${PROJECT_NAME}_tests})
if(${CMAKE_VERSION} VERSION_LESS "3.11.0")
message("Unit tests require CMake 3.11.0 or later")
else()
set(TEST_RUNNER "${PROJECT_NAME}_test")
enable_testing()

include(FetchContent)
FetchContent_Declare(
  googletest
  URL https://github.com/google/googletest/releases/download/v1.18.0/googletest-1.18.0.tar.gz
  URL_HASH SHA256=6e3191c1455468b3fc35a417fb565c1c5071aee1b7e7f85e30cf48a98d37d8b5
  DOWNLOAD_EXTRACT_TIMESTAMP TRUE
)
set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)
set(INSTALL_GTEST OFF CACHE BOOL "Disable installation of googletest" FORCE)

FetchContent_MakeAvailable(googletest)

add_executable(${TEST_RUNNER}
  daemon/test/daemon_plugin_test.cc
  ${PLUGIN_SOURCES}
)
apply_standard_settings(${TEST_RUNNER})
target_include_directories(${TEST_RUNNER} PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(${TEST_RUNNER} PRIVATE flutter)
target_link_libraries(${TEST_RUNNER} PRIVATE PkgConfig::GTK)
target_link_libraries(${TEST_RUNNER} PRIVATE gtest_main gmock)

include(GoogleTest)
gtest_discover_tests(${TEST_RUNNER})

endif()
endif()
