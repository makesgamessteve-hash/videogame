cmake_minimum_required(VERSION 3.24)
project(bytestorm VERSION 0.0.1 LANGUAGES C)

set(CMAKE_C_STANDARD 17)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

option(BS_TESTS "Build unit tests" ON)
option(BS_COVERAGE "Instrument for coverage (gcc/clang)" OFF)
option(BS_FUZZ "Build libFuzzer targets (clang)" OFF)

if(EMSCRIPTEN)
  set(BS_TESTS OFF)
endif()

# ---- SDL3 (pinned) -------------------------------------------------------
include(FetchContent)
set(SDL_SHARED OFF CACHE BOOL "" FORCE)
set(SDL_STATIC ON CACHE BOOL "" FORCE)
set(SDL_TEST_LIBRARY OFF CACHE BOOL "" FORCE)
set(SDL_EXAMPLES OFF CACHE BOOL "" FORCE)
FetchContent_Declare(SDL3
  GIT_REPOSITORY https://github.com/libsdl-org/SDL.git
  GIT_TAG release-3.4.20
  GIT_SHALLOW TRUE)
FetchContent_MakeAvailable(SDL3)

# ---- Lua 5.4 (vendored) --------------------------------------------------
file(GLOB LUA_SRC third_party/lua/*.c)
add_library(lua54 STATIC ${LUA_SRC})
target_include_directories(lua54 PUBLIC third_party/lua)
if(UNIX AND NOT APPLE AND NOT EMSCRIPTEN)
  target_compile_definitions(lua54 PRIVATE LUA_USE_LINUX)
  target_link_libraries(lua54 PUBLIC m)
elseif(APPLE)
  target_compile_definitions(lua54 PRIVATE LUA_USE_MACOSX)
endif()

# ---- Engine library ------------------------------------------------------
file(GLOB_RECURSE ENGINE_SRC CONFIGURE_DEPENDS src/*.c)
list(REMOVE_ITEM ENGINE_SRC ${CMAKE_CURRENT_SOURCE_DIR}/src/main.c)
add_library(bsengine STATIC ${ENGINE_SRC})
target_include_directories(bsengine PUBLIC src third_party/stb)
target_link_libraries(bsengine PUBLIC SDL3::SDL3-static lua54)
if(MSVC)
  target_compile_options(bsengine PRIVATE /W4 /wd4100 /wd4996)
  target_compile_definitions(bsengine PUBLIC _CRT_SECURE_NO_WARNINGS)
else()
  target_compile_options(bsengine PRIVATE -Wall -Wextra -Wno-unused-parameter)
  if(NOT EMSCRIPTEN)
    target_link_libraries(bsengine PUBLIC m)
  endif()
endif()
if(BS_COVERAGE)
  target_compile_options(bsengine PRIVATE --coverage -O0 -g)
  target_link_options(bsengine PUBLIC --coverage)
endif()

# ---- Game executable -----------------------------------------------------
add_executable(bytestorm src/main.c)
target_link_libraries(bytestorm PRIVATE bsengine)

if(EMSCRIPTEN)
  set_target_properties(bytestorm PROPERTIES SUFFIX ".html"
    LINK_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/web/shell.html;${CMAKE_CURRENT_SOURCE_DIR}/web/webxr.js;${CMAKE_CURRENT_SOURCE_DIR}/web/share.js")
  target_link_options(bytestorm PRIVATE
    -sMIN_WEBGL_VERSION=2 -sMAX_WEBGL_VERSION=2 -sALLOW_MEMORY_GROWTH=1
    -lidbfs.js -sEXPORTED_RUNTIME_METHODS=ccall,FS,addRunDependency,removeRunDependency,HEAPF32,GL
    --shell-file ${CMAKE_CURRENT_SOURCE_DIR}/web/shell.html
    "SHELL:--js-library ${CMAKE_CURRENT_SOURCE_DIR}/web/webxr.js"
    "SHELL:--js-library ${CMAKE_CURRENT_SOURCE_DIR}/web/share.js"
    -sEXPORTED_FUNCTIONS=_main,_malloc,_free,_bs_xr_begin,_bs_xr_end,_bs_xr_input,_bs_xr_frame
    --preload-file ${CMAKE_CURRENT_SOURCE_DIR}/data@/data)
else()
  # data/ lives beside the binary, never inside it
  add_custom_command(TARGET bytestorm POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory
            ${CMAKE_CURRENT_SOURCE_DIR}/data $<TARGET_FILE_DIR:bytestorm>/data)
endif()

# ---- Tests ---------------------------------------------------------------
if(BS_TESTS)
  enable_testing()
  file(GLOB C_TESTS CONFIGURE_DEPENDS tests/c/*.c)
  add_executable(bs_tests ${C_TESTS})
  target_include_directories(bs_tests PRIVATE third_party/utest tests/c)
  target_link_libraries(bs_tests PRIVATE bsengine)
  target_compile_definitions(bs_tests PRIVATE BS_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}")
  add_test(NAME c_unit COMMAND bs_tests WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR})
  add_test(NAME smoke COMMAND bytestorm --headless --frames 120 --data ${CMAKE_CURRENT_SOURCE_DIR}/data)
  set_tests_properties(smoke PROPERTIES LABELS "gl")
  add_test(NAME lua_unit COMMAND bytestorm --headless --data ${CMAKE_CURRENT_SOURCE_DIR}/data
           --test ${CMAKE_CURRENT_SOURCE_DIR}/tests/lua
           --save-dir ${CMAKE_BINARY_DIR}/test_saves
           --lua-coverage ${CMAKE_BINARY_DIR}/lua.info)
  add_test(NAME example_mod COMMAND bytestorm --headless --data ${CMAKE_CURRENT_SOURCE_DIR}/data
           --mods ${CMAKE_CURRENT_SOURCE_DIR}/docs/example-mods --test ${CMAKE_CURRENT_SOURCE_DIR}/tests/mod
           --save-dir ${CMAKE_BINARY_DIR}/mod_saves --lua-coverage ${CMAKE_BINARY_DIR}/example_mod.info)
  # The genre games, each played through by a bot (slow, so in their own test)
  add_test(NAME genre_games COMMAND bytestorm --headless --data ${CMAKE_CURRENT_SOURCE_DIR}/data
           --test ${CMAKE_CURRENT_SOURCE_DIR}/tests/genres
           --save-dir ${CMAKE_BINARY_DIR}/genre_saves --lua-coverage ${CMAKE_BINARY_DIR}/genre_games.info)
  # Every gallery cart must install and run in the real game.
  add_test(NAME gallery_setup COMMAND ${CMAKE_COMMAND} -DSRC=${CMAKE_CURRENT_SOURCE_DIR}/gallery
           -DDST=${CMAKE_BINARY_DIR}/gallery_saves -P ${CMAKE_CURRENT_SOURCE_DIR}/tools/gallery_setup.cmake)
  add_test(NAME gallery_carts COMMAND bytestorm --headless --data ${CMAKE_CURRENT_SOURCE_DIR}/data
           --save-dir ${CMAKE_BINARY_DIR}/gallery_saves --tool import_check
           --lua-coverage ${CMAKE_BINARY_DIR}/gallery.info)
  set_tests_properties(gallery_setup PROPERTIES FIXTURES_SETUP gallery)
  set_tests_properties(gallery_carts PROPERTIES FIXTURES_REQUIRED gallery)
  # Automated game tests: each scenario plays the real game headlessly (needs GL).
  file(GLOB SCENARIOS CONFIGURE_DEPENDS tests/game/scenario_*.lua)
  foreach(sc ${SCENARIOS})
    get_filename_component(name ${sc} NAME_WE)
    add_test(NAME ${name} COMMAND bytestorm --headless --frames 36000 --data ${CMAKE_CURRENT_SOURCE_DIR}/data
             --save-dir ${CMAKE_BINARY_DIR}/test_saves --scenario ${sc}
             --lua-coverage ${CMAKE_BINARY_DIR}/${name}.info)
    set_tests_properties(${name} PROPERTIES LABELS "game;gl")
  endforeach()
endif()

# ---- Fuzzing (untrusted input: compilers, JSON, .vox) --------------------
if(BS_FUZZ)
  target_compile_options(bsengine PRIVATE -fsanitize=fuzzer-no-link,address)
  target_link_options(bsengine PUBLIC -fsanitize=address)
  foreach(t python asm json vox c scheme haskell)
    set(names python asm json vox c scheme haskell)
    list(FIND names ${t} idx)
    add_executable(fuzz_${t} tests/fuzz/fuzz_targets.c)
    target_compile_definitions(fuzz_${t} PRIVATE FUZZ_TARGET=${idx}
      FUZZ_PRELUDE="${CMAKE_CURRENT_SOURCE_DIR}/data/core/kite/Prelude.hs")
    target_compile_options(fuzz_${t} PRIVATE -fsanitize=fuzzer,address)
    target_link_options(fuzz_${t} PRIVATE -fsanitize=fuzzer,address)
    target_link_libraries(fuzz_${t} PRIVATE bsengine)
  endforeach()
endif()
