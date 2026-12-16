cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "authenticode_channels.cpp"
  "flutter_window.cpp"
  "main.cpp"
  "media_channels.cpp"
  "store_channels.cpp"
  "mf_video_encoder.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# Binary hardening, stated explicitly instead of relying on toolchain
# defaults: ASLR (incl. high-entropy VA), DEP/NX, Control Flow Guard and
# stack cookies. /sdl adds the SDL checks (banned-function and related
# warnings become errors, on top of the existing /W4 /WX).
target_compile_options(${BINARY_NAME} PRIVATE /guard:cf /GS /sdl)
target_link_options(${BINARY_NAME} PRIVATE
  /DYNAMICBASE /NXCOMPAT /HIGHENTROPYVA /guard:cf)

# Add preprocessor definitions for the build version.
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

# Disable Windows macros that collide with C++ standard library functions.
target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

# Add dependency libraries and include directories. Add any application-specific
# dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib")
# Media Foundation H.264/AAC encoding and video reading (MP4 export and
# the post screen's video_frame channel), plus WIC for frame images.
target_link_libraries(${BINARY_NAME} PRIVATE
  "mfplat.lib" "mfreadwrite.lib" "mfuuid.lib" "mf.lib" "ole32.lib"
  "oleaut32.lib"
  "windowscodecs.lib")
# Windows.Services.Store (Microsoft Store subscription purchase) via
# C++/WinRT projection headers from the Windows SDK.
target_link_libraries(${BINARY_NAME} PRIVATE "windowsapp.lib")
# Authenticode verification of the bundled WebView2 bootstrapper
# before it is executed (WinVerifyTrust + signer certificate checks).
target_link_libraries(${BINARY_NAME} PRIVATE "wintrust.lib" "crypt32.lib")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)
