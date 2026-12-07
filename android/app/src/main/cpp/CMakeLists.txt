cmake_minimum_required(VERSION 3.22.1)
project(niarim_irodori LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(ANDROID_ABI STREQUAL "arm64-v8a")
  # speech.cpp / ggml is compiled only for the validated ARM64 backend.
  set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
  set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
  set(GGML_CPU ON CACHE BOOL "" FORCE)
  set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
  set(GGML_CUDA OFF CACHE BOOL "" FORCE)
  set(GGML_VULKAN OFF CACHE BOOL "" FORCE)
  set(GGML_OPENCL OFF CACHE BOOL "" FORCE)
  set(GGML_METAL OFF CACHE BOOL "" FORCE)
  set(GGML_WEBGPU OFF CACHE BOOL "" FORCE)
  set(GGML_BUILD_TESTS OFF CACHE BOOL "" FORCE)
  set(GGML_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)

  set(SPEECH_CPP_SOURCE_DIR "${CMAKE_CURRENT_LIST_DIR}/../../../../third_party/speech.cpp")
  if(NOT EXISTS "${SPEECH_CPP_SOURCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "speech.cpp submodule missing; run git submodule update --init --recursive")
  endif()
  add_subdirectory("${SPEECH_CPP_SOURCE_DIR}" speech_cpp EXCLUDE_FROM_ALL)

  # speech.cpp also declares its host CLI and validation executables in the
  # same directory as the C API library. Gradle's externalNativeBuild asks
  # Ninja for the default target, which must not compile host-only tools such
  # as speech-cli (its POSIX process-spawn code is unavailable on Android).
  # Keep the shared C API library and its ggml dependencies in the default
  # build, while making every unrelated executable and the unused static
  # duplicate explicit opt-in targets.
  get_property(SPEECH_CPP_TARGETS
    DIRECTORY "${SPEECH_CPP_SOURCE_DIR}"
    PROPERTY BUILDSYSTEM_TARGETS)
  foreach(SPEECH_CPP_TARGET IN LISTS SPEECH_CPP_TARGETS)
    get_target_property(SPEECH_CPP_TARGET_TYPE "${SPEECH_CPP_TARGET}" TYPE)
    if(SPEECH_CPP_TARGET_TYPE STREQUAL "EXECUTABLE" OR
       SPEECH_CPP_TARGET STREQUAL "speech-static")
      set_property(TARGET "${SPEECH_CPP_TARGET}" PROPERTY EXCLUDE_FROM_ALL TRUE)
    endif()
  endforeach()

  add_library(niarim_irodori SHARED niarim_irodori_jni.cpp)
  target_include_directories(niarim_irodori PRIVATE "${SPEECH_CPP_SOURCE_DIR}/include")
  target_link_libraries(niarim_irodori PRIVATE speech)
else()
  # Preserve installation and the existing Android system-TTS fallback on
  # 32-bit ARM and x86_64 until a native inference backend is validated there.
  add_library(niarim_irodori SHARED niarim_irodori_unavailable.cpp)
endif()

find_library(android-log-lib log)
target_link_libraries(niarim_irodori PRIVATE "${android-log-lib}")
