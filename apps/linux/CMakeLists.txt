# Métro Pocket — Linux native app (C11 + GTK 4 + json-glib), TASK 009-C.
#   core/   pure logic (GLib + json-glib), port of the Android :core module
#   app/    GTK 4 user interface
#   tests/  core tests (GLib g_test), run by ctest
# Shared files are read from the repository (single source of truth) and copied into
# <build>/share/metro-pocket at configure time; the app reads only that folder.
cmake_minimum_required(VERSION 3.25)
project(metro_pocket_linux VERSION 0.1.0 LANGUAGES C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

option(MP_SANITIZE "Build with AddressSanitizer + UndefinedBehaviorSanitizer (LeakSanitizer included)" OFF)
option(MP_BUILD_APP "Build the GTK 4 app (OFF = core and tests only)" ON)

get_filename_component(MP_REPO "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(MP_SHARED_DIR "${MP_REPO}/shared" CACHE PATH "shared/ folder (fixtures, translations, tokens)")
set(MP_FONTS_DIR "${MP_REPO}/design/assets/fonts" CACHE PATH "bundled OFL fonts")
set(MP_GOLDEN_FILE "${MP_REPO}/apps/macos/Tests/MetroPocketUITests/Golden/mochi-v2-cells.json" CACHE FILEPATH "Mochi golden cells")

find_package(PkgConfig REQUIRED)
pkg_check_modules(CORE REQUIRED IMPORTED_TARGET glib-2.0>=2.80 json-glib-1.0>=1.8)

add_compile_definitions(_POSIX_C_SOURCE=200809L G_LOG_DOMAIN="metro-pocket"
                        GLIB_VERSION_MIN_REQUIRED=GLIB_VERSION_2_80)
add_compile_options(-Wall -Wextra -Werror -Wshadow -Wformat=2 -Wstrict-prototypes -Wmissing-prototypes
                    -Wno-missing-field-initializers -fno-strict-aliasing)
if(MP_SANITIZE)
  add_compile_options(-fsanitize=address,undefined -fno-sanitize-recover=undefined -fno-omit-frame-pointer -O1 -g)
  add_link_options(-fsanitize=address,undefined)
endif()

# ---- data folder: copies of the shared files the app needs (configure_file re-runs when a source changes)
set(MP_DATA_DIR "${CMAKE_BINARY_DIR}/share/metro-pocket")
file(GLOB MP_FIXTURES CONFIGURE_DEPENDS "${MP_SHARED_DIR}/test-fixtures/*.json")
foreach(f IN LISTS MP_FIXTURES)
  get_filename_component(n "${f}" NAME)
  configure_file("${f}" "${MP_DATA_DIR}/fixtures/${n}" COPYONLY)
endforeach()
configure_file("${MP_SHARED_DIR}/translations/strings.json" "${MP_DATA_DIR}/translations/strings.json" COPYONLY)
configure_file("${MP_SHARED_DIR}/design-tokens/tokens.json" "${MP_DATA_DIR}/tokens/tokens.json" COPYONLY)
foreach(n PixelifySans-wght.ttf PressStart2P-Regular.ttf OFL-PixelifySans.txt OFL-PressStart2P.txt)
  configure_file("${MP_FONTS_DIR}/${n}" "${MP_DATA_DIR}/fonts/${n}" COPYONLY)
endforeach()

# ---- core
add_library(mpcore STATIC
  core/mp_json.c core/mp_time.c core/mp_model.c core/mp_rules.c
  core/mp_l10n.c core/mp_settings.c core/mp_sprite.c core/mp_provider.c)
target_include_directories(mpcore PUBLIC core)
target_link_libraries(mpcore PUBLIC PkgConfig::CORE)

# ---- core tests
enable_testing()
add_executable(test-core tests/test_core.c)
target_link_libraries(test-core PRIVATE mpcore)
target_compile_definitions(test-core PRIVATE
  MP_SHARED_DIR="${MP_SHARED_DIR}" MP_GOLDEN_FILE="${MP_GOLDEN_FILE}"
  MP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}" MP_BUILD_DATA_DIR="${MP_DATA_DIR}")
add_test(NAME core COMMAND test-core)
# Same tests with the process in another time zone: every displayed time must still be Paris time.
add_test(NAME core-tz-new-york COMMAND test-core)
set_tests_properties(core-tz-new-york PROPERTIES ENVIRONMENT "TZ=America/New_York")
add_test(NAME core-tz-seoul COMMAND test-core)
set_tests_properties(core-tz-seoul PROPERTIES ENVIRONMENT "TZ=Asia/Seoul")

# ---- GTK 4 app
if(MP_BUILD_APP)
  pkg_check_modules(GUI REQUIRED IMPORTED_TARGET gtk4>=4.14 fontconfig)
  add_executable(metro-pocket
    app/main.c app/app_state.c app/widgets.c app/home.c app/route.c app/settings_view.c app/testlog.c)
  target_link_libraries(metro-pocket PRIVATE mpcore PkgConfig::GUI m)
  target_compile_definitions(metro-pocket PRIVATE MP_DATA_DIR_DEFAULT="${MP_DATA_DIR}")
  configure_file(app/style.css "${MP_DATA_DIR}/style.css" COPYONLY)
endif()
