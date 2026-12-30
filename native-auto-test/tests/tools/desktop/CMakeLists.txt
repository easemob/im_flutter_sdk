cmake_minimum_required(VERSION 3.24)
project(DesktopContractTests LANGUAGES CXX)
# Tests ONLY. The real target in im_cpp_test requires an installed SDK.
find_package(Python3 REQUIRED COMPONENTS Interpreter)
find_package(Threads REQUIRED)
find_package(nlohmann_json 3.11 CONFIG REQUIRED)
if(NOT EXISTS "${CORE_SOURCE}/desktop/sdk/src/backend.h")
  message(FATAL_ERROR "Set CORE_SOURCE to emclient-linux #2491 sources")
endif()
set(CMAKE_CXX_STANDARD 17)
set(sdk "${CORE_SOURCE}/desktop/sdk")
file(GLOB managers CONFIGURE_DEPENDS "${sdk}/src/managers/*.cpp")
add_custom_command(OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/defaults.inc"
  COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/defaults.py" "${sdk}/src"
  DEPENDS defaults.py "${sdk}/src/backend.h" "${sdk}/src/thread_backend.h")
add_library(test_wrapper SHARED
  "${sdk}/src/client.cpp" "${sdk}/src/message_validation.cpp" ${managers}
  backend.cpp "${CMAKE_CURRENT_BINARY_DIR}/defaults.inc")
if(EXISTS "${sdk}/include/emclient/test_support.h")
  target_sources(test_wrapper PRIVATE "${sdk}/src/test_support.cpp")
  set(has_extension TRUE)
endif()
target_include_directories(test_wrapper PUBLIC "${sdk}/include"
  PRIVATE "${sdk}/src" "${CORE_SOURCE}/3rd_party/rapidjson/include" "${CMAKE_CURRENT_BINARY_DIR}")
# Exercise the public symbol boundary used by Desktop on Linux. Never install this test library.
set(exports "${CORE_SOURCE}/desktop/cmake/linux.exports")
set_target_properties(test_wrapper PROPERTIES CXX_VISIBILITY_PRESET hidden
  VISIBILITY_INLINES_HIDDEN YES LINK_DEPENDS "${exports}")
target_compile_definitions(test_wrapper PUBLIC EMCLIENT_SHARED
  PRIVATE EMCLIENT_BUILDING_SDK RAPIDJSON_NAMESPACE=easemob)
target_link_options(test_wrapper PRIVATE "LINKER:--version-script=${exports}" "LINKER:-z,defs")
target_precompile_headers(test_wrapper PRIVATE "${sdk}/src/client_internal.h")
target_link_libraries(test_wrapper PUBLIC Threads::Threads)
if(DEFINED HOST_SOURCE)
  include("${HOST_SOURCE}/sources.cmake")
  add_executable(offline_peer ${host_sources})
  target_precompile_headers(offline_peer PRIVATE "${HOST_SOURCE}/bridge.h")
  target_compile_options(offline_peer PRIVATE -Wall -Wextra -Wpedantic)
  target_link_libraries(offline_peer PRIVATE test_wrapper nlohmann_json::nlohmann_json)
  add_executable(codec_test codec.cpp "${HOST_SOURCE}/message.cpp")
  target_include_directories(codec_test PRIVATE "${HOST_SOURCE}")
  target_compile_options(codec_test PRIVATE -UNDEBUG)
  target_link_libraries(codec_test PRIVATE test_wrapper nlohmann_json::nlohmann_json)
  target_precompile_headers(codec_test REUSE_FROM offline_peer)
  enable_testing()
  add_test(NAME codec COMMAND codec_test)
  if(has_extension)
    add_test(NAME qa_protocol COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/qa_contract.py" $<TARGET_FILE:offline_peer>)
  else()
    # The stock contract includes explicit assertions for missing test SDK capabilities.
    add_test(NAME protocol COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/contract.py" $<TARGET_FILE:offline_peer>)
    add_test(NAME integration COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/integration.py" $<TARGET_FILE:offline_peer>)
  endif()
endif()
