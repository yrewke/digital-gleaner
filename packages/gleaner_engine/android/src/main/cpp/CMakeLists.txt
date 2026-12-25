# QuickJS-ng for the JS retry path, the same release as the Windows build
# (lib/src/pins.dart). Built as a program but named like a library, because
# Android only lets an app execute files from its native library folder.
cmake_minimum_required(VERSION 3.22.1)
project(gleaner_qjs C)
include(FetchContent)
FetchContent_Declare(quickjs
    URL https://github.com/quickjs-ng/quickjs/archive/refs/tags/v0.18.0.tar.gz
    URL_HASH SHA256=28bcd89aa3683fd2a946537e5ce3f11cc46b5cbf3383c7561aaef3df5ff9f1dd)
FetchContent_MakeAvailable(quickjs)
set_target_properties(qjs_exe PROPERTIES
    OUTPUT_NAME "libqjs.so"
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_LIBRARY_OUTPUT_DIRECTORY}")
