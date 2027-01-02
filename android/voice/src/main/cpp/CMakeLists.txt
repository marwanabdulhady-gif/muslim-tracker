# espeak-ng with Egyptian Arabic (GPL-3.0), which the coach's voice asks how
# words are said. It stays a program of its own that the app runs; Android only
# lets an app run programs that are packed like libraries, hence the name.
cmake_minimum_required(VERSION 3.18)
project(korrasti_reader LANGUAGES C CXX)

set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
foreach(option USE_MBROLA USE_LIBSONIC USE_LIBPCAUDIO USE_ASYNC ENABLE_TESTS COMPILE_INTONATIONS ESPEAK_COMPAT)
  set(${option} OFF CACHE BOOL "" FORCE)
endforeach()
add_subdirectory(${VOICE_DIR}/src/espeak-ng espeak-ng EXCLUDE_FROM_ALL)
set_target_properties(espeak-ng-bin PROPERTIES
  OUTPUT_NAME libkorrasti_reader.so
  RUNTIME_OUTPUT_DIRECTORY "${CMAKE_LIBRARY_OUTPUT_DIRECTORY}")
target_link_options(espeak-ng-bin PRIVATE -Wl,-z,max-page-size=16384)
