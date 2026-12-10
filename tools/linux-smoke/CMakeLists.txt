cmake_minimum_required(VERSION 3.25)
project(metro_pocket_linux_smoke C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)

option(MP_SANITIZE "Build with AddressSanitizer + UndefinedBehaviorSanitizer" OFF)

find_package(PkgConfig REQUIRED)
pkg_check_modules(GTK4 REQUIRED IMPORTED_TARGET gtk4)
pkg_check_modules(JSONGLIB REQUIRED IMPORTED_TARGET json-glib-1.0)

add_compile_options(-Wall -Wextra -Werror)
if(MP_SANITIZE)
  add_compile_options(-fsanitize=address,undefined -fno-omit-frame-pointer -fno-sanitize-recover=all)
  add_link_options(-fsanitize=address,undefined)
endif()

# Short name: Linux process names are cut to 15 characters, and pkill/pgrep -x match that name.
add_executable(mp-smoke main.c)
target_link_libraries(mp-smoke PRIVATE PkgConfig::GTK4)

add_executable(smoke-test smoke_test.c)
target_link_libraries(smoke-test PRIVATE PkgConfig::JSONGLIB)

enable_testing()
add_test(NAME env-checks COMMAND smoke-test)
