cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "flutter_window.cpp"
  "main.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# Add preprocessor definitions for the build version.
#
# Phase 4.6: the runner template only emits these when `flutter build` is passed
# --build-name/--build-number, and our CI build passes neither, so the exe in
# the installer said 1.0.0 while the installer said 0.3.0. Read pubspec.yaml here
# instead: right-click → Properties on the installed goye.exe now shows the same
# version as the Add/Remove Programs entry, with or without those flags.
if(NOT FLUTTER_VERSION)
  file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/../../pubspec.yaml" _version_line
       REGEX "^version:")
  list(LENGTH _version_line _version_count)
  if(_version_count GREATER 0)
    list(GET _version_line 0 _version_line)
    string(REGEX MATCH [[([0-9]+)\.([0-9]+)\.([0-9]+)(\+([0-9]+))?]] _ignored "${_version_line}")
    set(FLUTTER_VERSION_MAJOR "${CMAKE_MATCH_1}")
    set(FLUTTER_VERSION_MINOR "${CMAKE_MATCH_2}")
    set(FLUTTER_VERSION_PATCH "${CMAKE_MATCH_3}")
    if(CMAKE_MATCH_5)
      set(FLUTTER_VERSION_BUILD "${CMAKE_MATCH_5}")
    else()
      set(FLUTTER_VERSION_BUILD "0")
    endif()
    set(FLUTTER_VERSION "${FLUTTER_VERSION_MAJOR}.${FLUTTER_VERSION_MINOR}.${FLUTTER_VERSION_PATCH}")
    message(STATUS "Runner version from pubspec.yaml: ${FLUTTER_VERSION}+${FLUTTER_VERSION_BUILD}")
  else()
    message(WARNING "no version: line in pubspec.yaml; the exe will report 1.0.0")
    set(FLUTTER_VERSION "1.0.0")
    set(FLUTTER_VERSION_MAJOR "1")
    set(FLUTTER_VERSION_MINOR "0")
    set(FLUTTER_VERSION_PATCH "0")
    set(FLUTTER_VERSION_BUILD "0")
  endif()
endif()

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
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)
