cmake_minimum_required(VERSION 3.12)
project(LigetiLive3D LANGUAGES CXX)

# Path to a SuperCollider *source* checkout (only the headers are used):
#   git clone --depth 1 https://github.com/supercollider/supercollider.git ~/src/supercollider
#   cmake -B build -DSC_PATH=~/src/supercollider -DCMAKE_BUILD_TYPE=Release
set(SC_PATH "" CACHE PATH "Path to SuperCollider source tree")
if(NOT EXISTS "${SC_PATH}/include/plugin_interface/SC_PlugIn.hpp")
    message(FATAL_ERROR "Set -DSC_PATH=/path/to/supercollider (source checkout)")
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()

# On Apple Silicon build a universal binary so it loads in any SC build.
if(APPLE AND NOT CMAKE_OSX_ARCHITECTURES)
    set(CMAKE_OSX_ARCHITECTURES "arm64;x86_64")
endif()

set(PLUGIN_EXT ".so")
if(APPLE)
    set(PLUGIN_EXT ".scx")
endif()

function(add_sc_plugin NAME)
    add_library(${NAME} MODULE plugins/${NAME}/${NAME}.cpp)
    target_include_directories(${NAME} PRIVATE
        ${SC_PATH}/include/plugin_interface
        ${SC_PATH}/include/common
        ${SC_PATH}/common)
    set_target_properties(${NAME} PROPERTIES PREFIX "" SUFFIX ${PLUGIN_EXT})
    if(CMAKE_CXX_COMPILER_ID MATCHES "Clang|GNU")
        target_compile_options(${NAME} PRIVATE -Wall -Wextra -O3 -ffast-math)
    endif()
    install(TARGETS ${NAME} LIBRARY DESTINATION LigetiLive3D)
    install(FILES plugins/${NAME}/${NAME}.sc DESTINATION LigetiLive3D)
endfunction()

add_sc_plugin(SpinDelayB)
add_sc_plugin(JIResonatorB)
