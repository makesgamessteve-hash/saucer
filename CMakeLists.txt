# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.20)
project(saucer VERSION 0.1.0 LANGUAGES C)

option(SAUCER_BUILD_GAME "Build the SDL3/OpenGL game binary" ON)
option(SAUCER_BUILD_TESTS "Build unit tests" ON)
option(SAUCER_COVERAGE "Instrument engine core for gcov" OFF)
option(SAUCER_FETCH_SDL "Fetch and build SDL3 from source if not found" ON)
option(SAUCER_SANITIZE "Build with ASan/UBSan" OFF)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE RelWithDebInfo)
endif()

# Determinism: no fast-math, no FMA contraction.
if(MSVC)
  add_compile_options(/fp:precise /W3 /D_CRT_SECURE_NO_WARNINGS)
else()
  add_compile_options(-ffp-contract=off -fno-fast-math)
endif()
if(SAUCER_SANITIZE AND NOT MSVC)
  add_compile_options(-fsanitize=address,undefined -fno-omit-frame-pointer)
  add_link_options(-fsanitize=address,undefined)
endif()

# ---- Lua 5.4 (vendored, with the fixed-seed determinism patch) ----
file(GLOB LUA_SOURCES third_party/lua/*.c)
add_library(saucer_lua STATIC ${LUA_SOURCES})
target_include_directories(saucer_lua PUBLIC third_party/lua)
if(UNIX AND NOT EMSCRIPTEN)
  target_compile_definitions(saucer_lua PRIVATE LUA_USE_POSIX)
endif()
if(UNIX)
  target_link_libraries(saucer_lua PUBLIC m)
endif()

# ---- Engine core (pure C, no SDL: everything that is unit tested) ----
set(CORE_SOURCES
  engine/src/core/sx_engine.c engine/src/core/sx_fs.c engine/src/core/sx_input.c engine/src/core/sx_light.c
  engine/src/core/sx_log.c engine/src/core/sx_math.c engine/src/core/sx_mesh.c engine/src/core/sx_material.c
  engine/src/core/sx_net.c engine/src/core/sx_net_udp.c
  engine/src/core/sx_mod.c engine/src/core/sx_phys.c engine/src/core/sx_procgen.c
  engine/src/core/sx_render.c engine/src/core/sx_replay.c engine/src/core/sx_rng.c
  engine/src/core/sx_script.c engine/src/core/sx_ser.c engine/src/core/sx_touch.c
  engine/src/core/sx_vfs.c engine/src/core/sx_xr.c)
add_library(saucer_core STATIC ${CORE_SOURCES})
add_library(saucer_stb STATIC engine/src/core/sx_stb.c)
target_include_directories(saucer_stb PUBLIC third_party/stb)
target_include_directories(saucer_core PUBLIC engine/src/core third_party/stb)
target_link_libraries(saucer_core PUBLIC saucer_lua saucer_stb)
if(WIN32)
  target_link_libraries(saucer_core PUBLIC ws2_32)
endif()
if(NOT MSVC)
  target_compile_options(saucer_core PRIVATE -Wall -Wextra -Wno-unused-parameter)
endif()
if(SAUCER_COVERAGE)
  target_compile_options(saucer_core PRIVATE --coverage -O0 -g)
  target_link_options(saucer_core PUBLIC --coverage)
endif()

# ---- Headless binary (no SDL) ----
add_executable(saucer_headless engine/src/main_headless.c)
target_link_libraries(saucer_headless PRIVATE saucer_core)
if(EMSCRIPTEN)
  # Node test runner: real filesystem access to the repo, exit code passthrough.
  target_link_options(saucer_headless PRIVATE -sNODERAWFS=1 -sEXIT_RUNTIME=1 -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=1048576)
endif()

# ---- Game binary (SDL3 + OpenGL 3.3 / WebGL2) ----
if(SAUCER_BUILD_GAME)
  if(EMSCRIPTEN)
    add_executable(saucer engine/src/platform/sx_sdl_main.c engine/src/platform/sx_gl.c engine/src/platform/sx_audio.c)
    target_link_libraries(saucer PRIVATE saucer_core)
    target_compile_options(saucer PRIVATE -sUSE_SDL=3)
    target_link_options(saucer PRIVATE -sUSE_SDL=3 -sMAX_WEBGL_VERSION=2 -sMIN_WEBGL_VERSION=2
      -sALLOW_MEMORY_GROWTH=1 -sFORCE_FILESYSTEM=1 -sINVOKE_RUN=0 -sSTACK_SIZE=1048576 -sEXPORTED_RUNTIME_METHODS=FS,callMain,ccall
      -sEXPORTED_FUNCTIONS=_main,_saucer_xr_set_available,_saucer_xr_begin,_saucer_xr_end,_saucer_xr_frame,_saucer_xr_set_view,_saucer_xr_set_head,_saucer_xr_set_control,_saucer_xr_set_hand,_saucer_xr_set_joints,_saucer_xr_haptic_take,_saucer_xr_haptic_ms,_saucer_xr_pref_mode,_saucer_net_push,_saucer_net_status,_saucer_set_safe_area,_malloc,_free
      --js-library ${CMAKE_SOURCE_DIR}/web/saucer_xr.js --pre-js ${CMAKE_SOURCE_DIR}/web/saucer_net.js
      --shell-file ${CMAKE_SOURCE_DIR}/web/shell.html)
    set_target_properties(saucer PROPERTIES SUFFIX ".html")
  else()
    find_package(SDL3 CONFIG QUIET)
    if(NOT SDL3_FOUND AND SAUCER_FETCH_SDL)
      include(FetchContent)
      set(SDL_SHARED OFF CACHE BOOL "" FORCE)
      set(SDL_STATIC ON CACHE BOOL "" FORCE)
      set(SDL_TEST_LIBRARY OFF CACHE BOOL "" FORCE)
      FetchContent_Declare(SDL3 GIT_REPOSITORY https://github.com/libsdl-org/SDL.git GIT_TAG release-3.2.10 GIT_SHALLOW TRUE)
      FetchContent_MakeAvailable(SDL3)
    endif()
    add_executable(saucer engine/src/platform/sx_sdl_main.c engine/src/platform/sx_gl.c engine/src/platform/sx_audio.c)
    target_link_libraries(saucer PRIVATE saucer_core SDL3::SDL3)
    if(NOT MSVC)
      target_compile_options(saucer PRIVATE -Wall -Wextra -Wno-unused-parameter)
    endif()
    if(WIN32)
      set_target_properties(saucer PROPERTIES WIN32_EXECUTABLE OFF)
    endif()
  endif()
  # Assets live beside the binary, never inside it: copy data/ next to the executable.
  add_custom_command(TARGET saucer POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory ${CMAKE_SOURCE_DIR}/data $<TARGET_FILE_DIR:saucer>/data
    COMMAND ${CMAKE_COMMAND} -E make_directory $<TARGET_FILE_DIR:saucer>/mods
    COMMAND ${CMAKE_COMMAND} -DROOT=$<TARGET_FILE_DIR:saucer> -P ${CMAKE_SOURCE_DIR}/tools/make_index.cmake
    COMMENT "Copying data/ beside the binary")
endif()

# ---- Tests ----
if(SAUCER_BUILD_TESTS)
  enable_testing()
  file(GLOB C_TESTS tests/c/test_*.c)
  add_executable(saucer_tests tests/c/test_main.c ${C_TESTS})
  target_link_libraries(saucer_tests PRIVATE saucer_core)
  target_compile_definitions(saucer_tests PRIVATE SAUCER_SOURCE_DIR="${CMAKE_SOURCE_DIR}")
  if(EMSCRIPTEN)
    # runs under node (CMAKE_CROSSCOMPILING_EMULATOR) against the real repo files
    target_link_options(saucer_tests PRIVATE -sNODERAWFS=1 -sEXIT_RUNTIME=1 -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=1048576)
  endif()
  add_test(NAME c_unit COMMAND saucer_tests WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  set(USERDIR ${CMAKE_BINARY_DIR}/test-user)
  set(HL saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR} --quiet)
  add_test(NAME lua_unit COMMAND ${HL} --test-lua tests/lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_boot COMMAND ${HL} --seed 42 --script tests/game/boot.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_slice COMMAND ${HL} --seed 42 --script tests/game/slice.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_slice_seed7 COMMAND ${HL} --seed 7 --script tests/game/slice.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_slice_restore_every_tick COMMAND ${HL} --seed 42 --script tests/game/slice.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_interior COMMAND ${HL} --seed 42 --script tests/game/interior.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_fold COMMAND ${HL} --seed 42 --script tests/game/fold.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_tractor COMMAND ${HL} --seed 42 --script tests/game/tractor.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_city COMMAND ${HL} --seed 42 --legacy-pins --script tests/game/city.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-realistic-lighting: light switches, sun outside, lamps inside, shadow presets
  # add-relic-stations: the first relic slice (the debug entry adds the Vyrr warren relic to the sector)
  add_test(NAME game_relic COMMAND ${HL} --seed 42 --relic-slice --script tests/game/relic.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_relic_seed7 COMMAND ${HL} --seed 7 --relic-slice --script tests/game/relic.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_relic_play COMMAND ${HL} --seed 42 --legacy-pins --script tests/game/relic_play.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_relic_locks COMMAND ${HL} --seed 42 --legacy-pins --script tests/game/relic_locks.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_relic_locks_seed7 COMMAND ${HL} --seed 7 --legacy-pins --script tests/game/relic_locks.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_megacity COMMAND ${HL} --seed 42 --legacy-pins --script tests/game/megacity.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_megacity_seed7 COMMAND ${HL} --seed 7 --legacy-pins --script tests/game/megacity.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_lighting COMMAND ${HL} --seed 42 --script tests/game/lighting.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # the home test saves and loads: give each run its own user dir so parallel ctest runs cannot race
  add_test(NAME game_home COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-home --quiet
           --seed 42 --script tests/game/home.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_home_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-home-ret --quiet --seed 42 --script tests/game/home.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-home-layout: edit mode, reachability, guest home-life
  add_test(NAME game_homeedit COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-homeedit --quiet
           --seed 42 --script tests/game/homeedit.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_homeedit_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-homeedit-ret --quiet --seed 42 --script tests/game/homeedit.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-room-plans: presets, cabin swap, finishes, guest apply (VERSION stays 25)
  add_test(NAME game_plans COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-plans --quiet
           --seed 42 --script tests/game/plans.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_plans_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-plans-ret --quiet --seed 42 --script tests/game/plans.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_plans_guest COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-plans-guest --quiet
           --seed 42 --local-players 2 --viewports 2 --script tests/game/plans_guest.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-home-garden-2: pots, light, compost, harvest into the pantry (VERSION stays 25)
  add_test(NAME game_garden2 COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-garden2 --quiet
           --seed 42 --script tests/game/garden2.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_garden2_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-garden2-ret --quiet --seed 42 --script tests/game/garden2.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_garden2_guest COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-garden2-guest --quiet
           --seed 42 --local-players 2 --viewports 2 --script tests/game/garden2_guest.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-galley-2: learned recipes, a shared meal, the crock (VERSION stays 25)
  add_test(NAME game_galley2 COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-galley2 --quiet
           --seed 42 --script tests/game/galley2.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_galley2_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-galley2-ret --quiet --seed 42 --script tests/game/galley2.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_galley2_guest COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-galley2-guest --quiet
           --seed 42 --local-players 2 --viewports 2 --script tests/game/galley2_guest.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-fold-annex: bedroom fold door, stub, unfurl, greenhouse, refused fold (VERSION 26)
  add_test(NAME game_annex COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-annex --quiet
           --seed 42 --script tests/game/annex.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_annex_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-annex-ret --quiet --seed 42 --script tests/game/annex.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_annex_guest COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-annex-guest --quiet
           --seed 42 --local-players 2 --viewports 2 --script tests/game/annex_guest.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-annex-rooms: pool, swim, Refreshed, observatory (VERSION stays 26)
  add_test(NAME game_annex_rooms COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-annex-rooms --quiet
           --seed 42 --script tests/game/annex_rooms.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_annex_rooms_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-annex-rooms-ret --quiet --seed 42 --script tests/game/annex_rooms.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_annex_rooms_guest COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-annex-rooms-guest --quiet
           --seed 42 --local-players 2 --viewports 2 --script tests/game/annex_rooms_guest.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-pets: species, needs, AI, habitat, guest care (VERSION stays 26)
  add_test(NAME game_pets COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-pets --quiet
           --seed 42 --script tests/game/pets.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_pets_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-pets-ret --quiet --seed 42 --script tests/game/pets.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_pets_guest COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-pets-guest --quiet
           --seed 42 --local-players 2 --viewports 2 --script tests/game/pets_guest.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-decor-sources: relic decor, a planet souvenir, guest placement (VERSION stays 25)
  add_test(NAME game_decorgen COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-decorgen --quiet
           --seed 42 --script tests/game/decorgen.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_decorgen_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-decorgen-ret --quiet --seed 42 --script tests/game/decorgen.lua --restore-every-tick
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_decorgen_guest COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-decorgen-guest --quiet
           --seed 42 --local-players 2 --viewports 2 --script tests/game/decorgen_guest.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # saves: write a seed-plus-diff save with one player, then load it into a two-player game (own user dir, ordered)
  add_test(NAME game_saves_write COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-saves --quiet
           --seed 42 --script tests/game/saves_write.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_saves_load COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-saves --quiet
           --seed 7 --local-players 2 --viewports 2 --script tests/game/saves_load.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  set_tests_properties(game_saves_write PROPERTIES FIXTURES_SETUP saves_slot)
  set_tests_properties(game_saves_load PROPERTIES FIXTURES_REQUIRED saves_slot)
  # milestone 3: identify + trade, a sentry encounter, the mystery chain (trade and mystery save and load)
  add_test(NAME game_trade COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-trade --quiet
           --seed 42 --script tests/game/trade.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_sentries COMMAND ${HL} --seed 42 --ticks 72000 --script tests/game/sentries.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-strategic-sentries: suspicion meter, guarded finds, power-cell sabotage, the Spotter tag, the site alarm
  add_test(NAME game_strategic COMMAND ${HL} --seed 42 --ticks 72000 --script tests/game/strategic.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_mystery COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-mystery --quiet
           --seed 42 --ticks 60000 --script tests/game/mystery.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-run-story: the first clue of the run's story, beamed up, filed, saved and loaded (own user dir: it saves)
  add_test(NAME game_story COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-story --quiet
           --seed 42 --script tests/game/story.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_story_seed7 COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-story7 --quiet
           --seed 7 --script tests/game/story.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_story_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-story-ret
           --quiet --seed 42 --script tests/game/story.lua --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # milestone 4: holodeck programs, an upgrade, cooking, the bookshelf and the TV (saves at the trader)
  add_test(NAME game_holodeck COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-holo --quiet
           --seed 42 --script tests/game/holodeck.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # milestone 5: pocket the saucer at a station, walk it, trade on foot, chase the pickpocket, unfold in a hangar
  add_test(NAME game_station COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-station --quiet
           --seed 42 --ticks 40000 --script tests/game/station.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_station_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-station-ret --quiet --seed 42 --ticks 40000 --script tests/game/station.lua
           --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_station_seed7 COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-station7
           --quiet --seed 7 --ticks 40000 --script tests/game/station.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-station-fauna: a station's herd on foot (curious and shy, never hostile, snatched credits come back)
  add_test(NAME game_fauna COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-fauna --quiet
           --seed 42 --ticks 40000 --script tests/game/fauna.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_fauna_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-fauna-ret --quiet --seed 42 --ticks 40000 --script tests/game/fauna.lua
           --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-station-fauna F4: relic creatures press the Villa gently aside, a leviathan naps across a door, limpets ride the dome
  add_test(NAME game_relicfauna COMMAND ${HL} --seed 42 --relic-slice --script tests/game/relicfauna.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_relicfauna_seed7 COMMAND ${HL} --seed 7 --relic-slice --script tests/game/relicfauna.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-alien-stations: dock at a big alien station, walk its alien wing, leave from the far hangar in a pod
  add_test(NAME game_alien COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-alien --quiet
           --seed 42 --ticks 40000 --script tests/game/alien.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_alien_seed9 COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-alien9 --quiet
           --seed 9 --ticks 40000 --script tests/game/alien.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-dock-land-eva slice 1: land on gear, the hull door and stairs, fold and unfold the Villa from outside
  add_test(NAME game_hatch COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-hatch --quiet
           --seed 42 --ticks 40000 --script tests/game/hatch.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_hatch_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-hatch-ret --quiet --seed 42 --ticks 40000 --script tests/game/hatch.lua
           --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-dock-land-eva slice 2: the station's tractor dock, the bay, the station door, pocket and unpocket in the bay
  add_test(NAME game_dock COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-dock --quiet
           --seed 42 --ticks 60000 --script tests/game/dock.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_dock_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-dock-ret --quiet --seed 42 --ticks 60000 --script tests/game/dock.lua
           --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-dock-land-eva slice 3: land on a wreck, a moon, a planet, an asteroid, a rooftop pad and a plaza; the ground gives way
  add_test(NAME game_land_anywhere COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --legacy-pins --user-dir ${USERDIR}-land --quiet
           --seed 42 --ticks 60000 --script tests/game/land_anywhere.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_land_anywhere_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --legacy-pins
           --user-dir ${USERDIR}-land-ret --quiet --seed 42 --ticks 60000 --script tests/game/land_anywhere.lua
           --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-dock-land-eva slice 4: the EVA kit: helmet, jetpack, return assist, emergency teleport
  add_test(NAME game_eva COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-eva --quiet
           --seed 42 --ticks 60000 --script tests/game/eva.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_eva_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-eva-ret --quiet --seed 42 --ticks 60000 --script tests/game/eva.lua
           --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # milestone 7: step out in a derelict, crawl, turn a hand-lock, shut the grid, fail with the Lifeline, recover the cache
  add_test(NAME game_excursion COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-excursion --quiet
           --seed 42 --ticks 40000 --script tests/game/excursion.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_excursion_restore_every_tick COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR}
           --user-dir ${USERDIR}-excursion-ret --quiet --seed 42 --ticks 40000 --script tests/game/excursion.lua
           --restore-every-tick WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_excursion_seed7 COMMAND saucer_headless --root ${CMAKE_SOURCE_DIR} --user-dir ${USERDIR}-excursion7
           --quiet --seed 7 --ticks 40000 --script tests/game/excursion.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # milestone 8: four local players, party fold jumps, the multi-sector mystery to an ending
  add_test(NAME game_widerdark COMMAND ${HL} --seed 42 --coop --viewports 4 --ticks 90000 --legacy-pins --script tests/game/widerdark.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # the inputs-only co-op session behind tests/replays/coop_seed42.srep
  add_test(NAME game_coop_replay COMMAND ${HL} --seed 42 --coop --viewports 4 --script tests/game/coop_replay.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # true 3D flight: vertical flight and a multi-level derelict traversal
  # add-havens-debt: the bots' retreat trap (b05b: seed 2026, hardcore) is escapable
  add_test(NAME game_retreat_trap COMMAND ${HL} --seed 2026 --hardcore --script tests/game/retreat_trap.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_vertical COMMAND ${HL} --seed 42 --script tests/game/vertical.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_derelict3d COMMAND ${HL} --seed 42 --script tests/game/derelict3d.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_derelict3d_seed7 COMMAND ${HL} --seed 7 --script tests/game/derelict3d.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_xr COMMAND ${HL} --seed 42 --script tests/game/xr.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # add-webxr-cockpit: hand tracking, constant scale and haptics through the engine, mocked poses
  add_test(NAME game_xr_hands COMMAND ${HL} --seed 42 --script tests/game/xr_hands.lua WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_coop COMMAND ${HL} --seed 42 --local-players 2 --viewports 2 --script tests/game/coop.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  add_test(NAME game_mods COMMAND ${HL} --seed 42 --mods-dir tests/fixtures/mods --script tests/game/mods.lua
           WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  # milestone 9: the web transport's JavaScript (codes, handshake, datagrams) under node
  find_program(NODE_EXE node)
  if(NODE_EXE)
    add_test(NAME web_net_js COMMAND ${NODE_EXE} tests/web/net_web.test.js WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
    # add-webxr-cockpit: the WebXR glue on a fake XRSession (probe, spaces, controllers, hand joints, haptics)
    add_test(NAME web_xr_js COMMAND ${NODE_EXE} tests/web/xr_web.test.js WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endif()
  # milestone 9: two machines on loopback (a host and an XR guest) play one universe in
  # lockstep, decorate a dome and visit it; a deliberate desync must be caught
  if(NOT EMSCRIPTEN)
    # milestone 9: the mod browser switches a mod off for the next start, and on again
    add_test(NAME game_mod_browser COMMAND ${CMAKE_COMMAND} -DHL=$<TARGET_FILE:saucer_headless> -DROOT=${CMAKE_SOURCE_DIR}
             -DUSER=${USERDIR}-modbrowser -P ${CMAKE_SOURCE_DIR}/tools/mod_browser.cmake
             WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
    set(NETL ${CMAKE_COMMAND} -DHL=$<TARGET_FILE:saucer_headless> -DROOT=${CMAKE_SOURCE_DIR})
    add_test(NAME game_netplay COMMAND ${NETL} -DUSER=${USERDIR}-net -DPORT=47831 -DSCRIPT=tests/game/netplay.lua
             -P ${CMAKE_SOURCE_DIR}/tools/net_loopback.cmake WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
    add_test(NAME game_netplay_seed7 COMMAND ${NETL} -DUSER=${USERDIR}-net7 -DPORT=47832 -DSEED=7 -DDELAY=5
             -DSCRIPT=tests/game/netplay.lua -P ${CMAKE_SOURCE_DIR}/tools/net_loopback.cmake
             WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
    add_test(NAME game_net_desync COMMAND ${NETL} -DUSER=${USERDIR}-netd -DPORT=47833 -DSCRIPT=tests/game/netdesync.lua
             -DEXPECT=desync -P ${CMAKE_SOURCE_DIR}/tools/net_loopback.cmake WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endif()
  add_test(NAME headless_run COMMAND ${HL} --seed 1 --ticks 600 --test WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  file(GLOB REPLAYS tests/replays/*.srep)
  foreach(r ${REPLAYS})
    get_filename_component(name ${r} NAME_WE)
    add_test(NAME replay_${name} COMMAND ${HL} --play ${r} WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
    # add-material-system: the material shading is render-only; every replay plays to the same hashes with it off
    add_test(NAME replay_${name}_materials_off COMMAND ${HL} --play ${r} --materials off WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endforeach()
  # plane-under-the-game (VERSION 27): the VERSION 26 recordings still play to their hashes once the fields the
  # endless plane added on purpose are projected out (atlas, plane_hash) and version reads 26: nothing else drifted
  foreach(name slice_seed42 coop_seed42)
    add_test(NAME replay_${name}_v26_projected COMMAND ${HL} --play tests/fixtures/replays/${name}_v26.srep
             --legacy-pins --materials off --hash-skip atlas,plane_hash,version=26,atlas_log,pacing WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endforeach()
  # add-zones-planner: the zone tuning and name marks changed the plane, so its hash in the state (plane_hash) moved;
  # the VERSION 27 recordings from before it replay with the old plane hash put back: nothing else drifted
  foreach(name slice_seed42 coop_seed42)
    add_test(NAME replay_${name}_v27_projected COMMAND ${HL} --play tests/fixtures/replays/${name}_v27.srep
             --legacy-pins --materials off --hash-skip plane_hash=-98651246339562237,atlas_log,pacing WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endforeach()
  # add-story-pull: a new game now lays the mystery on plane clue cells (sim/beacon.lua), so its echoes, story beats
  # and layout key moved on purpose. The add-zones-planner recordings replay in the legacy layout (--legacy-pins,
  # which adds no layout key) with the new discovery log and pacing director projected out: nothing else drifted
  foreach(name slice_seed42 coop_seed42)
    add_test(NAME replay_${name}_zones_projected COMMAND ${HL} --play tests/fixtures/replays/${name}_zones.srep
             --legacy-pins --materials off --hash-skip atlas_log,pacing,plane_hash=-5798689690358144296 WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endforeach()
  # add-havens-debt: the Haven lattice changed which systems are Havens, so the plane's hash in the state moved; the
  # add-story-pull recordings replay with the old plane hash put back (and no lit relays): nothing else drifted
  foreach(name slice_seed42 coop_seed42)
    add_test(NAME replay_${name}_story_projected COMMAND ${HL} --play tests/fixtures/replays/${name}_story.srep
             --materials off --hash-skip plane_hash=-5798689690358144296,relays WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endforeach()
  # (add-story-pull: these older recordings are of pinned universes too, so they replay with --legacy-pins)
  # add-material-system: the golden shots need the windowed game, Xvfb and python3 (off by default, run locally)
  option(SAUCER_GOLDEN_SHOTS "add the material golden-shot test (needs the game build, xvfb-run, python3)" OFF)
  if(SAUCER_GOLDEN_SHOTS)
    set(SAUCER_GAME_BINARY "${CMAKE_BINARY_DIR}/saucer" CACHE FILEPATH "the windowed game binary for golden shots")
    add_test(NAME golden_materials COMMAND ${CMAKE_SOURCE_DIR}/tools/shots/materials.sh ${SAUCER_GAME_BINARY}
             ${CMAKE_SOURCE_DIR} ${CMAKE_BINARY_DIR}/golden WORKING_DIRECTORY ${CMAKE_SOURCE_DIR})
  endif()
  # no test may hang CI: a game test that never reaches its end fails after this many seconds
  # (generous: ASan, coverage and --restore-every-tick builds are many times slower)
  set(SAUCER_TEST_TIMEOUT 1800 CACHE STRING "per-test CTest timeout in seconds")
  get_property(SAUCER_TESTS DIRECTORY PROPERTY TESTS)
  set_tests_properties(${SAUCER_TESTS} PROPERTIES TIMEOUT ${SAUCER_TEST_TIMEOUT})
endif()
