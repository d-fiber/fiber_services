cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "fiber_services")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "fiber_services_plugin")

set(BRIDGE_SOURCES
  "blackbox/bridge/crash.g.cpp"
  "blackbox/bridge/crash.g.h"
  "daemon/bridge/battery.g.cpp"
  "daemon/bridge/battery.g.h"
  "daemon/bridge/cpu.g.cpp"
  "daemon/bridge/cpu.g.h"
  "daemon/bridge/identity.g.cpp"
  "daemon/bridge/identity.g.h"
  "daemon/bridge/lifecycle.g.cpp"
  "daemon/bridge/lifecycle.g.h"
  "daemon/bridge/memory.g.cpp"
  "daemon/bridge/memory.g.h"
  "daemon/bridge/network.g.cpp"
  "daemon/bridge/network.g.h"
  "daemon/bridge/power_events.g.cpp"
  "daemon/bridge/power_events.g.h"
  "daemon/bridge/region.g.cpp"
  "daemon/bridge/region.g.h"
  "daemon/bridge/storage.g.cpp"
  "daemon/bridge/storage.g.h"
  "daemon/bridge/window.g.cpp"
  "daemon/bridge/window.g.h"
)

list(APPEND PLUGIN_SOURCES
  "blackbox/blackbox_plugin.cpp"
  "blackbox/blackbox_plugin.h"
  "blackbox/crash_file.cpp"
  "blackbox/crash_file.h"
  "daemon/daemon_plugin.cpp"
  "daemon/daemon_plugin.h"
  "daemon/core/background_work.cpp"
  "daemon/core/background_work.h"
  "daemon/core/byte_rounding.h"
  "daemon/core/change_notifier.h"
  "daemon/core/connectivity_hint.cpp"
  "daemon/core/connectivity_hint.h"
  "daemon/core/network_change_watcher.cpp"
  "daemon/core/network_change_watcher.h"
  "daemon/core/registry.cpp"
  "daemon/core/registry.h"
  "daemon/core/task_queue.cpp"
  "daemon/core/task_queue.h"
  "daemon/core/task_window.cpp"
  "daemon/core/task_window.h"
  "daemon/core/text.cpp"
  "daemon/core/text.h"
  "daemon/core/window_message_hub.cpp"
  "daemon/core/window_message_hub.h"
  "daemon/events/power_events/power_events_bridge.cpp"
  "daemon/events/power_events/power_events_bridge.h"
  "daemon/identity/identity_bridge.cpp"
  "daemon/identity/identity_bridge.h"
  "daemon/identity/identity_state.cpp"
  "daemon/identity/identity_state.h"
  "daemon/lifecycle/lifecycle_bridge.cpp"
  "daemon/lifecycle/lifecycle_bridge.h"
  "daemon/parts/battery/battery_bridge.cpp"
  "daemon/parts/battery/battery_bridge.h"
  "daemon/parts/battery/battery_state.cpp"
  "daemon/parts/battery/battery_state.h"
  "daemon/parts/cpu/cpu_bridge.cpp"
  "daemon/parts/cpu/cpu_bridge.h"
  "daemon/parts/cpu/cpu_load_meter.cpp"
  "daemon/parts/cpu/cpu_load_meter.h"
  "daemon/parts/cpu/cpu_state.cpp"
  "daemon/parts/cpu/cpu_state.h"
  "daemon/parts/memory/memory_bridge.cpp"
  "daemon/parts/memory/memory_bridge.h"
  "daemon/parts/memory/memory_pressure_watcher.cpp"
  "daemon/parts/memory/memory_pressure_watcher.h"
  "daemon/parts/memory/memory_state.cpp"
  "daemon/parts/memory/memory_state.h"
  "daemon/parts/network/network_bridge.cpp"
  "daemon/parts/network/network_bridge.h"
  "daemon/parts/network/network_probe.cpp"
  "daemon/parts/network/network_probe.h"
  "daemon/parts/network/network_state.cpp"
  "daemon/parts/network/network_state.h"
  "daemon/parts/region/region_bridge.cpp"
  "daemon/parts/region/region_bridge.h"
  "daemon/parts/region/region_state.cpp"
  "daemon/parts/region/region_state.h"
  "daemon/parts/storage/storage_bridge.cpp"
  "daemon/parts/storage/storage_bridge.h"
  "daemon/parts/storage/storage_state.cpp"
  "daemon/parts/storage/storage_state.h"
  "daemon/parts/window/window_bridge.cpp"
  "daemon/parts/window/window_bridge.h"
  "daemon/parts/window/window_state.cpp"
  "daemon/parts/window/window_state.h"
  ${BRIDGE_SOURCES}
)

set(PLUGIN_SYSTEM_LIBRARIES
  advapi32 iphlpapi ole32 shell32 uuid version winhttp)

add_library(${PLUGIN_NAME} SHARED
  "include/fiber_services/fiber_services_plugin_c_api.h"
  "fiber_services_plugin_c_api.cpp"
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
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)
target_link_libraries(${PLUGIN_NAME} PRIVATE ${PLUGIN_SYSTEM_LIBRARIES})

set(fiber_services_bundled_libraries
  ""
  PARENT_SCOPE
)

if (${include_${PROJECT_NAME}_tests})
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
  daemon/test/daemon_plugin_test.cpp
  ${PLUGIN_SOURCES}
)
apply_standard_settings(${TEST_RUNNER})
target_include_directories(${TEST_RUNNER} PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(${TEST_RUNNER} PRIVATE flutter_wrapper_plugin)
target_link_libraries(${TEST_RUNNER} PRIVATE ${PLUGIN_SYSTEM_LIBRARIES})
target_link_libraries(${TEST_RUNNER} PRIVATE gtest_main gmock)
add_custom_command(TARGET ${TEST_RUNNER} POST_BUILD
  COMMAND ${CMAKE_COMMAND} -E copy_if_different
  "${FLUTTER_LIBRARY}" $<TARGET_FILE_DIR:${TEST_RUNNER}>
)

include(GoogleTest)
gtest_discover_tests(${TEST_RUNNER})
endif()
