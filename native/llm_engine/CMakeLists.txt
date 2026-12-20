cmake_minimum_required(VERSION 3.20)
project(llm_engine LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# 外部源码目录（默认放在 _llm_work，可用 -D 覆盖）
set(GODOT_CPP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../_llm_work/godot-cpp" CACHE PATH "godot-cpp directory")
set(LLAMA_CPP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../_llm_work/llama.cpp" CACHE PATH "llama.cpp source directory")
set(LLAMA_BUILD_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../_llm_work/llama-build-android" CACHE PATH "llama.cpp build directory")

set(GODOTCPP_TARGET "template_release" CACHE STRING "" FORCE)
set(GODOTCPP_API_VERSION "4.7" CACHE STRING "" FORCE)
set(GODOTCPP_DISABLE_EXCEPTIONS ON CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

add_subdirectory("${GODOT_CPP_DIR}" "${CMAKE_BINARY_DIR}/godot-cpp" EXCLUDE_FROM_ALL)

add_library(llm_engine SHARED
    src/llm_engine.cpp
    src/register_types.cpp
)

target_include_directories(llm_engine PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    "${LLAMA_CPP_DIR}/include"
    "${LLAMA_CPP_DIR}/ggml/include"
)

# llama.cpp 静态库（由 NDK 工具链编译产物提供）
file(GLOB LLAMA_STATIC_LIBS
    "${LLAMA_BUILD_DIR}/src/*.a"
    "${LLAMA_BUILD_DIR}/ggml/src/*.a"
    "${LLAMA_BUILD_DIR}/ggml/src/ggml-cpu/*.a"
    "${LLAMA_BUILD_DIR}/ggml/src/ggml-base/*.a"
)
target_link_libraries(llm_engine PRIVATE godot-cpp ${LLAMA_STATIC_LIBS} log)

set_target_properties(llm_engine PROPERTIES
    PREFIX "lib"
    OUTPUT_NAME "llm_engine"
    POSITION_INDEPENDENT_CODE ON
    INSTALL_RPATH "$ORIGIN"
)