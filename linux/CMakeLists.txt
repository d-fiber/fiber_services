cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "fiber_services")
project(${PROJECT_NAME} LANGUAGES CXX)

set(PLUGIN_NAME "fiber_services_plugin")

list(APPEND PLUGIN_SOURCES
  "daemon_plugin.cc"
  "core/dbus_service.cc"
  "core/file_text.cc"
  "identity/device_info.cc"
  "identity/identity_bridge.cc"
  "parts/network/network_bridge.cc"
  "parts/network/internet_probe.cc"
  "parts/network/network_reachability.cc"
  "parts/network/probe_rules.cc"
  "parts/battery/battery_bridge.cc"
  "parts/window/window_bridge.cc"
  "parts/storage/storage_bridge.cc"
  "parts/storage/storage_state.cc"
  "parts/memory/memory_bridge.cc"
  "parts/region/region_bridge.cc"
  "parts/cpu/cpu_bridge.cc"
  "events/power_events/power_events_bridge.cc"
  "bridge/network.g.cc"
  "bridge/battery.g.cc"
  "bridge/window.g.cc"
  "bridge/storage.g.cc"
  "bridge/identity.g.cc"
  "bridge/lifecycle.g.cc"
  "bridge/memory.g.cc"
  "bridge/region.g.cc"
  "bridge/cpu.g.cc"
  "bridge/power_events.g.cc"
)

add_library(${PLUGIN_NAME} SHARED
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
  test/daemon_plugin_test.cc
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
