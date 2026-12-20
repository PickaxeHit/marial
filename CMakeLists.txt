cmake_minimum_required(VERSION 3.16)
project(marial LANGUAGES C)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(FLUTTER_WAYLAND_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../flutter-wayland"
    CACHE PATH "Path to flutter-wayland repository")

if(NOT EXISTS "${FLUTTER_WAYLAND_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "flutter-wayland not found at ${FLUTTER_WAYLAND_DIR}")
endif()

set(FLUTTER_WAYLAND_BUILD_LAUNCHER OFF CACHE BOOL "" FORCE)
set(FLUTTER_WAYLAND_BUILD_TESTS OFF CACHE BOOL "" FORCE)
add_subdirectory("${FLUTTER_WAYLAND_DIR}" "${CMAKE_CURRENT_BINARY_DIR}/flutter-wayland")

find_package(PkgConfig REQUIRED)
pkg_check_modules(DBUS REQUIRED IMPORTED_TARGET dbus-1)

add_executable(marial runner/main.c runner/auto_brightness.c)
set_target_properties(marial PROPERTIES
    C_STANDARD 11
    ENABLE_EXPORTS ON
)
target_link_libraries(marial PRIVATE flutter_wayland::host PkgConfig::DBUS m pthread)
target_compile_options(marial PRIVATE -Wall -Wextra)

add_executable(marial-screenshot utilities/screenshot/runner/main.c)
set_target_properties(marial-screenshot PROPERTIES
    C_STANDARD 11
    ENABLE_EXPORTS ON
)
target_link_libraries(marial-screenshot PRIVATE flutter_wayland::host m pthread)
target_compile_options(marial-screenshot PRIVATE -Wall -Wextra)

if(FLUTTER_ENGINE_LIBRARY)
    get_filename_component(MARIAL_ENGINE_DIR "${FLUTTER_ENGINE_LIBRARY}" DIRECTORY)
    set_target_properties(marial marial-screenshot PROPERTIES
        BUILD_RPATH "$ORIGIN/lib;${MARIAL_ENGINE_DIR}"
        INSTALL_RPATH "$ORIGIN/lib"
    )
endif()
