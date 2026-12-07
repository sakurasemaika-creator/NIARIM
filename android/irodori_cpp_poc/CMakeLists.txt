cmake_minimum_required(VERSION 3.22)
project(niarim_irodori_cpp_poc LANGUAGES C CXX)

if(NOT DEFINED SPEECH_CPP_SOURCE_DIR OR
   NOT EXISTS "${SPEECH_CPP_SOURCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "Set SPEECH_CPP_SOURCE_DIR to a checked-out speech.cpp source tree")
endif()

# Build a CPU-only, Android ARM64 variant first. GPU backends are deliberately
# disabled until CPU execution, model loading and memory behavior are measured.
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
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

add_subdirectory("${SPEECH_CPP_SOURCE_DIR}" speech_cpp EXCLUDE_FROM_ALL)

add_library(niarim_irodori_cpp_poc SHARED jni_probe.cpp)
target_include_directories(niarim_irodori_cpp_poc PRIVATE "${SPEECH_CPP_SOURCE_DIR}/include")
target_link_libraries(niarim_irodori_cpp_poc PRIVATE speech)
target_compile_features(niarim_irodori_cpp_poc PRIVATE cxx_std_17)
set_target_properties(niarim_irodori_cpp_poc PROPERTIES OUTPUT_NAME niarim_irodori_cpp_poc)
