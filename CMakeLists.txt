cmake_minimum_required(VERSION 3.16)
if(EXISTS "${CMAKE_SOURCE_DIR}/local_override.cmake")
    include("${CMAKE_SOURCE_DIR}/local_override.cmake")
    return()
endif()
include(local.cmake OPTIONAL)

# SwapTube, CPU edition. No CUDA, HIP or GPU of any kind is needed: the kernels under src/CUDA are
# compiled as ordinary C++ and run across all CPU cores through the shim in src/Compat.
project(swaptube LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()
message(STATUS "Project '${PROJECT_NAME}' (CPU rendering), build type ${CMAKE_BUILD_TYPE}")

option(SWAPTUBE_NATIVE "Tune for this machine's CPU (-march=native). Turn off if you move the binary between PCs." ON)

find_package(PkgConfig REQUIRED)
pkg_check_modules(FFMPEG REQUIRED IMPORTED_TARGET libswscale libavcodec libavformat libavdevice libavutil libavfilter)
pkg_check_modules(GLIB REQUIRED IMPORTED_TARGET glib-2.0 gobject-2.0)
pkg_check_modules(CAIRO REQUIRED IMPORTED_TARGET cairo)
pkg_check_modules(RSVG REQUIRED IMPORTED_TARGET librsvg-2.0)
pkg_check_modules(GDKPIXBUF REQUIRED IMPORTED_TARGET gdk-pixbuf-2.0)
pkg_check_modules(PNG REQUIRED IMPORTED_TARGET libpng)

# All .cpp files in src, except src/Projects/ (only the active project is built).
file(GLOB_RECURSE SOURCES CONFIGURE_DEPENDS "src/*.cpp")
list(FILTER SOURCES EXCLUDE REGEX "src/Projects/.*")
file(GLOB_RECURSE ACTIVE_PROJECT_SOURCE "src/Projects/.active_project.cpp")

# The compute kernels: .cu files, built as plain C++.
file(GLOB_RECURSE COMPUTE_SOURCES CONFIGURE_DEPENDS "src/CUDA/*.cu")
set_source_files_properties(${COMPUTE_SOURCES} PROPERTIES
    LANGUAGE CXX
    COMPILE_DEFINITIONS SWAPTUBE_CPU_COMPUTE
    COMPILE_OPTIONS "-x;c++;-include;cuda_runtime.h"
)

add_executable(${PROJECT_NAME} ${SOURCES} ${ACTIVE_PROJECT_SOURCE} ${COMPUTE_SOURCES})

target_include_directories(${PROJECT_NAME} PRIVATE src/Compat)
target_link_libraries(${PROJECT_NAME} PRIVATE
    PkgConfig::FFMPEG PkgConfig::GLIB PkgConfig::CAIRO PkgConfig::RSVG PkgConfig::GDKPIXBUF PkgConfig::PNG)

find_package(Threads REQUIRED)
target_link_libraries(${PROJECT_NAME} PRIVATE Threads::Threads)

target_compile_options(${PROJECT_NAME} PRIVATE -fdiagnostics-color=always -Wreorder)
if(CMAKE_BUILD_TYPE STREQUAL "Release")
    target_compile_options(${PROJECT_NAME} PRIVATE -O3)
endif()
if(SWAPTUBE_NATIVE)
    if(APPLE AND CMAKE_SYSTEM_PROCESSOR MATCHES "arm64|aarch64")
        # Apple Silicon: clang does not accept -march=native here, and the default arm64 target already uses
        # NEON and the M-series features, so there is nothing to add.
    else()
        target_compile_options(${PROJECT_NAME} PRIVATE -march=native)
    endif()
endif()
if(WIN32)
    # Some kernels keep sizeable arrays on the stack. Linux gives 8 MB by default, Windows 1-2 MB.
    target_link_options(${PROJECT_NAME} PRIVATE -Wl,--stack,33554432)
    target_compile_definitions(${PROJECT_NAME} PRIVATE _USE_MATH_DEFINES NOMINMAX)
endif()

message(STATUS "Configuration complete.")
