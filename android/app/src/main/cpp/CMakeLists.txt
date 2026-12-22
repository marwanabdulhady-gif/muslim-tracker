# Speech to text on the phone: parakeet.cpp (MIT, github.com/mudler/parakeet.cpp)
# as one library that shares nothing with the coach's llama.cpp.
cmake_minimum_required(VERSION 3.18)
project(korrasti_speech LANGUAGES C CXX)
include(FetchContent)

# Static, or its libggml*.so would clash with the ones of llama.cpp.
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(PARAKEET_WITH_CED OFF CACHE BOOL "" FORCE)
set(PARAKEET_WITH_VOICEDETECT OFF CACHE BOOL "" FORCE)
set(PARAKEET_BUILD_CLI OFF CACHE BOOL "" FORCE)
set(PARAKEET_BUILD_SERVER OFF CACHE BOOL "" FORCE)
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# parakeet.cpp expects to be the top project: point its paths at itself.
FetchContent_Declare(parakeet
  GIT_REPOSITORY https://github.com/mudler/parakeet.cpp
  GIT_TAG 01abde80dd018570f7590bf59fcb46a495e8c0c2
  GIT_SUBMODULES third_party/ggml
  PATCH_COMMAND sed -i "s/{CMAKE_SOURCE_DIR}/{CMAKE_CURRENT_SOURCE_DIR}/g" CMakeLists.txt)
FetchContent_MakeAvailable(parakeet)

add_library(korrasti_speech SHARED speech.cpp)
target_link_libraries(korrasti_speech PRIVATE -Wl,--whole-archive parakeet -Wl,--no-whole-archive)
target_link_options(korrasti_speech PRIVATE
  "-Wl,--version-script=${CMAKE_CURRENT_SOURCE_DIR}/speech.map" -Wl,--gc-sections -Wl,-z,max-page-size=16384)
set_target_properties(korrasti_speech PROPERTIES LINK_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/speech.map")
