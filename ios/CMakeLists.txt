cmake_minimum_required(VERSION 3.25)
project(NFSMWU_iOS LANGUAGES C CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(NFS_ROOT "${CMAKE_CURRENT_LIST_DIR}/..")
get_filename_component(NFS_ROOT "${NFS_ROOT}" ABSOLUTE)
set(RT "${NFS_ROOT}/tools/wiiu/tekken")
if(NOT EXISTS "${RT}/ios-derived/renderer.mm")
    message(FATAL_ERROR "Run python3 ios/prepare.py first")
endif()
option(NFS_HOST_TOOLS "Build the native RPX recompiler and WUA extraction tool" OFF)
include(FetchContent)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(ZSTD_BUILD_PROGRAMS OFF CACHE BOOL "" FORCE)
set(ZSTD_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(ZSTD_BUILD_SHARED OFF CACHE BOOL "" FORCE)
FetchContent_Declare(zstd URL https://github.com/facebook/zstd/archive/refs/tags/v1.5.7.tar.gz
    URL_HASH SHA256=37d7284556b20954e56e1ca85b80226768902e2edabd3b649e9e72c0c9012ee3
    SOURCE_SUBDIR build/cmake)
FetchContent_MakeAvailable(zstd)
add_library(nfs_zarchive STATIC "${RT}/third_party/ZArchive/src/zarchivereader.cpp"
    "${RT}/third_party/ZArchive/src/zarchivewriter.cpp" "${RT}/third_party/ZArchive/src/sha_256.c")
target_include_directories(nfs_zarchive PUBLIC "${RT}/third_party/ZArchive/include")
target_compile_options(nfs_zarchive PRIVATE "$<$<COMPILE_LANGUAGE:CXX>:-include;cstdlib>")
target_link_libraries(nfs_zarchive PUBLIC libzstd_static)
add_library(ZArchive::zarchive ALIAS nfs_zarchive)
find_package(ZLIB REQUIRED)
add_library(cafe_rpx STATIC "${RT}/recomp/src/rpx.cpp")
target_include_directories(cafe_rpx PUBLIC "${RT}/recomp/src" "${RT}/runtime/include")
target_link_libraries(cafe_rpx PUBLIC ZLIB::ZLIB)

if(NFS_HOST_TOOLS)
    add_library(cafe_recompiler STATIC "${RT}/recomp/src/ppc.cpp" "${RT}/recomp/src/function_table.cpp"
        "${RT}/recomp/src/program.cpp" "${RT}/recomp/src/codegen.cpp" "${RT}/recomp/src/text.cpp")
    target_link_libraries(cafe_recompiler PUBLIC cafe_rpx)
    add_executable(cafe-recomp "${RT}/recomp/src/recompile_main.cpp")
    target_link_libraries(cafe-recomp PRIVATE cafe_recompiler)
    if(WIN32)
        target_link_libraries(cafe-recomp PRIVATE bcrypt)
    elseif(NOT APPLE)
        find_package(OpenSSL REQUIRED)
        target_link_libraries(cafe-recomp PRIVATE OpenSSL::Crypto)
    endif()
    add_executable(wua_extract "${RT}/tools/wua_extract.cpp")
    target_link_libraries(wua_extract PRIVATE nfs_zarchive)
    enable_testing()
    add_executable(ios_display_settings_test "${RT}/ios-derived/display_settings.cpp" "${RT}/tests/display_settings_test.cpp")
    target_include_directories(ios_display_settings_test PRIVATE "${RT}/runtime/src")
    add_test(NAME display_settings COMMAND ios_display_settings_test "${CMAKE_BINARY_DIR}/display-settings-scratch")
    return()
endif()
if(NOT CMAKE_SYSTEM_NAME STREQUAL "iOS")
    message(FATAL_ERROR "Use -DCMAKE_SYSTEM_NAME=iOS, or -DNFS_HOST_TOOLS=ON")
endif()
enable_language(OBJCXX)
set(CMAKE_OBJCXX_STANDARD 20)
set(CMAKE_OBJCXX_STANDARD_REQUIRED ON)
if(POLICY CMP0157)
    cmake_policy(SET CMP0157 NEW)
endif()
if(POLICY CMP0195)
    cmake_policy(SET CMP0195 NEW)
endif()
if(NOT CMAKE_GENERATOR STREQUAL "Xcode")
    # Ninja does not infer Swift's iOS triple from the SDK/ARCHS as Xcode does.
    set(_swift_triple "arm64-apple-ios${CMAKE_OSX_DEPLOYMENT_TARGET}")
    if(CMAKE_OSX_SYSROOT MATCHES "[Ss]imulator")
        string(APPEND _swift_triple "-simulator")
    endif()
    set(CMAKE_Swift_FLAGS_INIT "-target ${_swift_triple}")
endif()
enable_language(Swift)

set(SDL_SHARED OFF CACHE BOOL "" FORCE)
set(SDL_STATIC ON CACHE BOOL "" FORCE)
set(SDL_TESTS OFF CACHE BOOL "" FORCE)
set(SDL_X11 OFF CACHE BOOL "" FORCE)
set(SDL_VULKAN OFF CACHE BOOL "" FORCE)
FetchContent_Declare(SDL3 GIT_REPOSITORY https://github.com/libsdl-org/SDL.git GIT_TAG release-3.2.10 GIT_SHALLOW TRUE)
FetchContent_MakeAvailable(SDL3)
FetchContent_Declare(vulkan_headers URL https://github.com/KhronosGroup/Vulkan-Headers/archive/69adb3b9f65bd88e3b1794dc04dd3a9de660f13b.tar.gz)
FetchContent_MakeAvailable(vulkan_headers)
set(SPIRV_CROSS_CLI OFF CACHE BOOL "" FORCE)
set(SPIRV_CROSS_ENABLE_TESTS OFF CACHE BOOL "" FORCE)
FetchContent_Declare(spirv_cross URL https://github.com/KhronosGroup/SPIRV-Cross/archive/41c2648c7d1d45b9c97922af2f6ad75e26802c29.tar.gz)
FetchContent_MakeAvailable(spirv_cross)
set(SHADERC_SKIP_TESTS ON CACHE BOOL "" FORCE)
set(SHADERC_SKIP_EXAMPLES ON CACHE BOOL "" FORCE)
set(SHADERC_SKIP_COPYRIGHT_CHECK ON CACHE BOOL "" FORCE)
set(SHADERC_SKIP_EXECUTABLES ON CACHE BOOL "" FORCE)
set(SHADERC_SKIP_INSTALL ON CACHE BOOL "" FORCE)
set(SPIRV_SKIP_EXECUTABLES ON CACHE BOOL "" FORCE)
set(SPIRV_SKIP_TESTS ON CACHE BOOL "" FORCE)
set(ENABLE_GLSLANG_BINARIES OFF CACHE BOOL "" FORCE)
set(ENABLE_GLSLANG_JS OFF CACHE BOOL "" FORCE)
set(ENABLE_HLSL OFF CACHE BOOL "" FORCE)
FetchContent_Declare(shaderc_src GIT_REPOSITORY https://github.com/google/shaderc.git GIT_TAG v2024.4 GIT_SHALLOW TRUE)
FetchContent_GetProperties(shaderc_src)
if(NOT shaderc_src_POPULATED)
    FetchContent_Populate(shaderc_src)
    find_package(Python3 REQUIRED COMPONENTS Interpreter)
    execute_process(COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/shaderc_deps.py" "${shaderc_src_SOURCE_DIR}" COMMAND_ERROR_IS_FATAL ANY)
    add_subdirectory("${shaderc_src_SOURCE_DIR}" "${shaderc_src_BINARY_DIR}")
endif()

file(GLOB OS_SOURCES CONFIGURE_DEPENDS "${RT}/runtime/src/os/*.cpp")
file(GLOB GX2_SOURCES CONFIGURE_DEPENDS "${RT}/runtime/src/gx2/*.cpp")
file(GLOB NFS_SOURCES CONFIGURE_DEPENDS "${RT}/runtime/src/nfs_*.cpp")
file(GLOB LATTE_SOURCES CONFIGURE_DEPENDS "${RT}/runtime/src/latte/*.cpp")
list(FILTER LATTE_SOURCES EXCLUDE REGEX "cafe_shader_main.cpp$")
set(ADDR "${RT}/third_party/addrlib")
add_library(amd_addrlib STATIC "${ADDR}/src/addrinterface.cpp" "${ADDR}/src/core/addrelemlib.cpp"
    "${ADDR}/src/core/addrlib.cpp" "${ADDR}/src/core/addrobject.cpp" "${ADDR}/src/r600/r600addrlib.cpp")
target_include_directories(amd_addrlib PUBLIC "${ADDR}/include" PRIVATE "${ADDR}/src")
target_compile_options(amd_addrlib PRIVATE -w)
file(GLOB H264_SOURCES "${NFS_ROOT}/tools/wiiu/h264bsd/src/*.c")
add_library(nfs_h264 STATIC ${H264_SOURCES})
target_include_directories(nfs_h264 PUBLIC "${NFS_ROOT}/tools/wiiu/h264bsd/src")
target_compile_options(nfs_h264 PRIVATE -w)
add_library(nfs_runtime OBJECT
    ${OS_SOURCES} ${GX2_SOURCES} ${NFS_SOURCES} ${LATTE_SOURCES}
    "${RT}/runtime/src/memory.cpp" "${RT}/runtime/src/loader.cpp" "${RT}/runtime/src/dispatch.cpp"
    "${RT}/runtime/src/diagnostics.cpp" "${RT}/runtime/src/exports.cpp" "${RT}/runtime/src/sysmem.cpp"
    "${RT}/runtime/src/vfs.cpp" "${RT}/runtime/src/wua.cpp"
    "${RT}/ios-derived/command_processor.cpp" "${RT}/ios-derived/renderer.mm" "${RT}/ios-derived/formats.cpp"
    "${RT}/runtime/src/gpu/display.cpp" "${RT}/runtime/src/gpu/looks.cpp"
    "${RT}/runtime/src/gpu/null_backend.cpp" "${RT}/runtime/src/gpu/overlay.cpp"
    "${RT}/runtime/src/gpu/replacements.cpp" "${RT}/runtime/src/gpu/shader_dump.cpp"
    "${RT}/runtime/src/gpu/tiling.cpp" "${RT}/runtime/src/gpu/vulkan/png.cpp"
    "${RT}/runtime/src/title/archive.cpp" "${RT}/runtime/src/title/image.cpp"
    "${RT}/runtime/src/host/audio.cpp" "${RT}/ios-derived/display_settings.cpp"
    "${RT}/runtime/src/host/game_settings.cpp" "${RT}/runtime/src/host/keymap.cpp"
    src/IOSHost.mm src/InputState.cpp src/RuntimeBoot.cpp src/MetalFormats.cpp src/BCDecode.cpp)
target_include_directories(nfs_runtime PUBLIC "${RT}/runtime/include" PRIVATE "${RT}/runtime/src" src
    "${spirv_cross_SOURCE_DIR}/..")
# renderer.mm includes <spirv_cross/spirv_cross_c.h>; preserve the upstream include spelling.
file(MAKE_DIRECTORY "${CMAKE_BINARY_DIR}/include")
file(CREATE_LINK "${spirv_cross_SOURCE_DIR}" "${CMAKE_BINARY_DIR}/include/spirv_cross" SYMBOLIC)
target_include_directories(nfs_runtime PRIVATE "${CMAKE_BINARY_DIR}/include")
target_compile_definitions(nfs_runtime PRIVATE NFS_PROBE=1 NFS_IOS=1)
target_compile_options(nfs_runtime PRIVATE $<$<COMPILE_LANGUAGE:OBJCXX>:-fobjc-arc> -Wno-deprecated-declarations)
target_link_libraries(nfs_runtime PUBLIC cafe_rpx nfs_zarchive amd_addrlib nfs_h264 shaderc
    spirv-cross-c spirv-cross-msl Vulkan::Headers SDL3::SDL3-static ZLIB::ZLIB
    "-framework UIKit" "-framework Metal" "-framework MetalFX" "-framework QuartzCore"
    "-framework GameController" "-framework AVFAudio")
# This target validates compilation of the actual runtime with no invented game tables.
add_library(NFSMWURuntime STATIC $<TARGET_OBJECTS:nfs_runtime>)
target_link_libraries(NFSMWURuntime PUBLIC nfs_runtime)
add_library(nfs_bridge OBJECT src/GameBridge.mm)
target_link_libraries(nfs_bridge PRIVATE nfs_runtime)
target_compile_options(nfs_bridge PRIVATE -fobjc-arc)
# Keep Swift and Objective-C++ in separate targets: CMake/Ninja's mixed-language
# object libraries omit Swift output rules. A Swift archive also links correctly in Xcode.
add_library(nfs_frontend STATIC src/App.swift src/GameView.swift src/TouchControls.swift)
add_dependencies(nfs_frontend nfs_bridge)
set_target_properties(nfs_frontend PROPERTIES
    XCODE_ATTRIBUTE_SWIFT_OBJC_BRIDGING_HEADER "${CMAKE_CURRENT_SOURCE_DIR}/src/GameBridge.h"
    XCODE_ATTRIBUTE_SWIFT_VERSION 5.0)
if(NOT CMAKE_GENERATOR STREQUAL "Xcode")
    target_compile_options(nfs_frontend PRIVATE "$<$<COMPILE_LANGUAGE:Swift>:-import-objc-header;${CMAKE_CURRENT_SOURCE_DIR}/src/GameBridge.h>")
endif()

set(NFS_GENERATED_DIR "" CACHE PATH "Private cafe-recomp output for your Hawaii.rpx")
if(NFS_GENERATED_DIR)
    if(NOT EXISTS "${NFS_GENERATED_DIR}/sources.cmake")
        message(FATAL_ERROR "NFS_GENERATED_DIR must contain cafe-recomp's sources.cmake")
    endif()
    include("${NFS_GENERATED_DIR}/sources.cmake")
    add_library(nfs_game OBJECT ${CAFE_GENERATED_SOURCES})
    target_include_directories(nfs_game PRIVATE "${RT}/runtime/include")
    target_compile_options(nfs_game PRIVATE -O2 -fno-exceptions -Wno-unused-label)
    add_executable(NFSMW12iOS MACOSX_BUNDLE $<TARGET_OBJECTS:nfs_bridge>)
    set_target_properties(NFSMW12iOS PROPERTIES LINKER_LANGUAGE Swift)
    target_link_libraries(NFSMW12iOS PRIVATE nfs_frontend nfs_runtime nfs_game)
    set_target_properties(NFSMW12iOS PROPERTIES MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/Info.plist"
        XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "com.kup3r.nfsmw12ios"
        XCODE_ATTRIBUTE_SWIFT_OBJC_BRIDGING_HEADER "${CMAKE_CURRENT_SOURCE_DIR}/src/GameBridge.h"
        XCODE_ATTRIBUTE_SWIFT_VERSION 5.0 XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "1,2"
        XCODE_ATTRIBUTE_CODE_SIGN_ENTITLEMENTS "${CMAKE_CURRENT_SOURCE_DIR}/NFSMW12iOS.entitlements")
else()
    message(STATUS "No translated game code: building the real iOS runtime library only. No game app or IPA will be fabricated.")
endif()
