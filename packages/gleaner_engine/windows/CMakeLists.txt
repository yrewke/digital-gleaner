cmake_minimum_required(VERSION 3.14)
cmake_policy(VERSION 3.14...3.25)
project(gleaner_engine LANGUAGES CXX)

set(PLUGIN_NAME "gleaner_engine_plugin")
add_library(${PLUGIN_NAME} SHARED "gleaner_engine_plugin_c_api.cpp")
apply_standard_settings(${PLUGIN_NAME})
set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)
target_include_directories(${PLUGIN_NAME} INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter)

set(gleaner_engine_bundled_libraries "" PARENT_SCOPE)
