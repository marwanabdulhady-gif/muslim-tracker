# The accurate speech to text: Cohere Transcribe Arabic, run by CrispASR's
# cohere.cpp (MIT, github.com/CrispStrobe/CrispASR). Only that one model and
# its ggml are built, into one library that shares nothing with the others.
cmake_minimum_required(VERSION 3.18)
project(korrasti_hear LANGUAGES C CXX)
include(FetchContent)
if(POLICY CMP0135)
  cmake_policy(SET CMP0135 NEW)
endif()

set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(GGML_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(GGML_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_CXX_STANDARD 20)
if(ANDROID_ABI STREQUAL "arm64-v8a")
  # Several times faster. The app asks hear_supported() before it uses it.
  set(GGML_CPU_ARM_ARCH "armv8.2-a+dotprod+fp16" CACHE STRING "" FORCE)
elseif(CMAKE_SYSTEM_PROCESSOR STREQUAL "x86_64" OR ANDROID_ABI STREQUAL "x86_64")
  foreach(set SSE42 AVX AVX2 BMI2 FMA F16C)
    set(GGML_${set} ON CACHE BOOL "" FORCE)
  endforeach()
endif()

FetchContent_Declare(ggml
  URL https://codeload.github.com/CrispStrobe/ggml/tar.gz/78f79429f4ed1a4051ca880b0c01a543f1e7ebff
  URL_HASH SHA256=0bc651a4df44e6c007ac5cdb28938c29026c092a521aee2f81e24f678a768a3a)
FetchContent_Declare(crispasr
  URL https://codeload.github.com/CrispStrobe/CrispASR/tar.gz/602013982de04e4c5cfce37a99451ee3b148907a
  URL_HASH SHA256=0d2c4a9df9b423d3009930ccfd92cb3f9d174d149490ccd844ec10a9b7c06907
  PATCH_COMMAND patch -p1 -N -i ${CMAKE_CURRENT_SOURCE_DIR}/repack.patch
  SOURCE_SUBDIR none)
FetchContent_MakeAvailable(ggml crispasr)

set(src ${crispasr_SOURCE_DIR}/src)
add_library(korrasti_hear SHARED hear.cpp ${src}/cohere.cpp ${src}/core/gguf_loader.cpp ${src}/core/mel.cpp ${src}/crispasr_imatrix.cpp)
target_include_directories(korrasti_hear PRIVATE ${src} ${crispasr_SOURCE_DIR}/include ${ggml_SOURCE_DIR}/src)
target_compile_options(korrasti_hear PRIVATE -O3 -w)
target_link_libraries(korrasti_hear PRIVATE ggml)
target_link_options(korrasti_hear PRIVATE
  "-Wl,--version-script=${CMAKE_CURRENT_SOURCE_DIR}/hear.map" -Wl,--gc-sections -Wl,--no-undefined -Wl,-z,max-page-size=16384)
set_target_properties(korrasti_hear PROPERTIES LINK_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/hear.map")
