cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "fiber_services")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "fiber_services_plugin")

set(BRIDGE_SOURCES
  "bridge/battery.g.cpp"
  "bridge/battery.g.h"
  "bridge/cpu.g.cpp"
  "bridge/cpu.g.h"
  "bridge/identity.g.cpp"
  "bridge/identity.g.h"
  "bridge/lifecycle.g.cpp"
  "bridge/lifecycle.g.h"
  "bridge/memory.g.cpp"
  "bridge/memory.g.h"
  "bridge/network.g.cpp"
  "bridge/network.g.h"
  "bridge/power_events.g.cpp"
  "bridge/power_events.g.h"
  "bridge/region.g.cpp"
  "bridge/region.g.h"
  "bridge/storage.g.cpp"
  "bridge/storage.g.h"
  "bridge/window.g.cpp"
  "bridge/window.g.h"
)

list(APPEND PLUGIN_SOURCES
  "daemon_plugin.cpp"
  "daemon_plugin.h"
  "core/background_work.cpp"
  "core/background_work.h"
  "core/byte_rounding.h"
  "core/change_notifier.h"
  "core/connectivity_hint.cpp"
  "core/connectivity_hint.h"
  "core/network_change_watcher.cpp"
  "core/network_change_watcher.h"
  "core/registry.cpp"
  "core/registry.h"
  "core/task_queue.cpp"
  "core/task_queue.h"
  "core/task_window.cpp"
  "core/task_window.h"
  "core/text.cpp"
  "core/text.h"
  "core/window_message_hub.cpp"
  "core/window_message_hub.h"
  "events/power_events/power_events_bridge.cpp"
  "events/power_events/power_events_bridge.h"
  "identity/identity_bridge.cpp"
  "identity/identity_bridge.h"
  "identity/identity_state.cpp"
  "identity/identity_state.h"
  "lifecycle/lifecycle_bridge.cpp"
  "lifecycle/lifecycle_bridge.h"
  "parts/battery/battery_bridge.cpp"
  "parts/battery/battery_bridge.h"
  "parts/battery/battery_state.cpp"
  "parts/battery/battery_state.h"
  "parts/cpu/cpu_bridge.cpp"
  "parts/cpu/cpu_bridge.h"
  "parts/cpu/cpu_load_meter.cpp"
  "parts/cpu/cpu_load_meter.h"
  "parts/cpu/cpu_state.cpp"
  "parts/cpu/cpu_state.h"
  "parts/memory/memory_bridge.cpp"
  "parts/memory/memory_bridge.h"
  "parts/memory/memory_pressure_watcher.cpp"
  "parts/memory/memory_pressure_watcher.h"
  "parts/memory/memory_state.cpp"
  "parts/memory/memory_state.h"
  "parts/network/network_bridge.cpp"
  "parts/network/network_bridge.h"
  "parts/network/network_probe.cpp"
  "parts/network/network_probe.h"
  "parts/network/network_state.cpp"
  "parts/network/network_state.h"
  "parts/region/region_bridge.cpp"
  "parts/region/region_bridge.h"
  "parts/region/region_state.cpp"
  "parts/region/region_state.h"
  "parts/storage/storage_bridge.cpp"
  "parts/storage/storage_bridge.h"
  "parts/storage/storage_state.cpp"
  "parts/storage/storage_state.h"
  "parts/window/window_bridge.cpp"
  "parts/window/window_bridge.h"
  "parts/window/window_state.cpp"
  "parts/window/window_state.h"
  ${BRIDGE_SOURCES}
)

set(PLUGIN_SYSTEM_LIBRARIES
  advapi32 iphlpapi ole32 shell32 uuid version winhttp)

add_library(${PLUGIN_NAME} SHARED
  "include/fiber_services/daemon_plugin_c_api.h"
  "daemon_plugin_c_api.cpp"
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
  test/daemon_plugin_test.cpp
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
