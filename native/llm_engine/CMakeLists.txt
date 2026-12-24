cmake_minimum_required(VERSION 3.20)
project(llm_engine LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# 外部源码目录（默认放在 _llm_work，可用 -D 覆盖）
set(GODOT_CPP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../_llm_work/godot-cpp" CACHE PATH "godot-cpp directory")
set(LLAMA_CPP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../_llm_work/llama.cpp" CACHE PATH "llama.cpp source directory")
if(WIN32)
    set(_llama_build_default "${CMAKE_CURRENT_SOURCE_DIR}/../../_llm_work/win/build-llama-win")
else()
    set(_llama_build_default "${CMAKE_CURRENT_SOURCE_DIR}/../../_llm_work/llama-build-android")
endif()
set(LLAMA_BUILD_DIR "${_llama_build_default}" CACHE PATH "llama.cpp build directory")
# 可选：传入预编译的 godot-cpp 静态库，避免重复编译
set(GODOT_CPP_LIB "" CACHE FILEPATH "prebuilt godot-cpp static library")
set(GODOT_CPP_GEN_INCLUDE "" CACHE PATH "generated include dir of godot-cpp build")

set(GODOTCPP_TARGET "template_release" CACHE STRING "" FORCE)
set(GODOTCPP_API_VERSION "4.7" CACHE STRING "" FORCE)
set(GODOTCPP_DISABLE_EXCEPTIONS ON CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

if(GODOT_CPP_LIB AND EXISTS "${GODOT_CPP_LIB}")
    # 复用已经编译好的 godot-cpp 静态库（例如交叉编译场景）
    add_library(godot-cpp STATIC IMPORTED GLOBAL)
    set_target_properties(godot-cpp PROPERTIES
        IMPORTED_LOCATION "${GODOT_CPP_LIB}"
        INTERFACE_INCLUDE_DIRECTORIES "${GODOT_CPP_DIR}/include;${GODOT_CPP_GEN_INCLUDE}"
    )
else()
    add_subdirectory("${GODOT_CPP_DIR}" "${CMAKE_BINARY_DIR}/godot-cpp" EXCLUDE_FROM_ALL)
endif()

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

if(WIN32)
    # Windows（MinGW 交叉编译）：静态链接 C/C++ 运行库与 OpenMP，避免依赖外部 DLL
    target_link_libraries(llm_engine PRIVATE godot-cpp -Wl,--start-group ${LLAMA_STATIC_LIBS} -Wl,--end-group)
    target_link_libraries(llm_engine PRIVATE -fopenmp -static -static-libgcc -static-libstdc++)
else()
    target_link_libraries(llm_engine PRIVATE godot-cpp ${LLAMA_STATIC_LIBS} log)
endif()

set_target_properties(llm_engine PROPERTIES
    PREFIX "lib"
    OUTPUT_NAME "llm_engine"
    POSITION_INDEPENDENT_CODE ON
    INSTALL_RPATH "$ORIGIN"
)

if(WIN32)
    set_target_properties(llm_engine PROPERTIES
        SUFFIX ".dll"
        OUTPUT_NAME "llm_engine.windows.template_release.x86_64"
    )
endif()