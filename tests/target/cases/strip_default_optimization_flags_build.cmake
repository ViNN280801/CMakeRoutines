# End-to-end check of strip_default_optimization_flags
# (optimizations/OptimizationLevelConfig.cmake) with the real compiler of this
# configure: fixtures/strip_default_optimization is configured and built twice,
# without and with the call, in Release.
#   - the command line of a configured target has one optimization level with
#     the call, two without it (CMake's default, then the level);
#   - a target that is not configured has none with the call, the default
#     without it;
#   - cl.exe warns D9025 (overriding /O2 with /O1) without the call, never with it;
#   - print_build_info(TARGET) names the level that is applied, and
#     print_build_info() without a target still works.
# The command lines are read from compile_commands.json, which a single-config
# generator writes; the D9025 and print_build_info checks run on every
# generator. Runs before any case simulates another platform.

include("${_module_root}/optimizations/OptimizationLevelConfig.cmake")
include("${_module_root}/utils/GenerateBuildInfo.cmake")

set(_sdb_fixture "${CMAKE_CURRENT_LIST_DIR}/../fixtures/strip_default_optimization")
get_property(_sdb_multi_config GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)

if(MSVC)
  set(_sdb_level_flag "/O1")
elseif(CMAKE_CXX_COMPILER_ID MATCHES "^(GNU|Clang|AppleClang)$")
  set(_sdb_level_flag "-O1")
else()
  set(_sdb_level_flag "")
endif()

if(CMAKE_CROSSCOMPILING)
  message(STATUS "strip_default_optimization_flags_build: skipped (cross-compiling)")
elseif(NOT _sdb_level_flag)
  message(STATUS "strip_default_optimization_flags_build: skipped (compiler ${CMAKE_CXX_COMPILER_ID})")
else()
  # Configures and builds the fixture in Release. <out_dir>, <out_configure>
  # and <out_build> are the build tree and the two outputs.
  function(_sdb_run strip print out_dir out_configure out_build)
    set(_dir "${CMAKE_CURRENT_BINARY_DIR}/_ct_strip_default_optimization_${strip}")
    file(REMOVE_RECURSE "${_dir}")
    execute_process(
      COMMAND ${CMAKE_COMMAND}
        -S "${_sdb_fixture}" -B "${_dir}"
        -G "${CMAKE_GENERATOR}"
        "-DCMAKE_BUILD_TYPE=Release"
        "-DCMAKE_C_COMPILER=${CMAKE_C_COMPILER}"
        "-DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER}"
        "-DMODULE_ROOT=${_module_root}"
        "-DLEVEL=STANDARD"
        "-DSTRIP=${strip}"
        "-DPRINT=${print}"
      RESULT_VARIABLE _rc
      OUTPUT_VARIABLE _configure
      ERROR_VARIABLE _configure_err)
    if(NOT _rc EQUAL 0)
      _ct_fail("strip_default_optimization fixture (STRIP=${strip}): configure failed\n${_configure}${_configure_err}")
    endif()
    execute_process(
      COMMAND ${CMAKE_COMMAND} --build "${_dir}" --config Release
      RESULT_VARIABLE _rc
      OUTPUT_VARIABLE _build
      ERROR_VARIABLE _build_err)
    if(NOT _rc EQUAL 0)
      _ct_fail("strip_default_optimization fixture (STRIP=${strip}): build failed\n${_build}${_build_err}")
    endif()
    set(${out_dir} "${_dir}" PARENT_SCOPE)
    set(${out_configure} "${_configure}${_configure_err}" PARENT_SCOPE)
    set(${out_build} "${_build}${_build_err}" PARENT_SCOPE)
  endfunction()

  # The optimization levels on the command line of <target> in <dir>.
  function(_sdb_levels dir target out_var)
    file(READ "${dir}/compile_commands.json" _json)
    set(_levels "")
    string(REGEX MATCHALL "\"command\": \"[^\n]*\"," _entries "${_json}")
    foreach(_entry IN LISTS _entries)
      if(NOT _entry MATCHES "CMakeFiles[/\\\\]+${target}\\.dir")
        continue()
      endif()
      string(REGEX REPLACE "^\"command\": \"(.*)\",$" "\\1" _command "${_entry}")
      string(REPLACE "\\\\" "/" _command "${_command}")
      string(REGEX MATCHALL "[^ ]+" _words "${_command}")
      foreach(_word IN LISTS _words)
        _gbinfo_level_of_token("${_word}" _level)
        if(NOT "${_level}" STREQUAL "")
          list(APPEND _levels "${_level}")
        endif()
      endforeach()
    endforeach()
    set(${out_var} "${_levels}" PARENT_SCOPE)
  endfunction()

  function(_sdb_expect_levels dir target count what)
    _ct_increment()
    _sdb_levels("${dir}" "${target}" _levels)
    list(LENGTH _levels _n)
    if(NOT _n EQUAL ${count})
      _ct_fail("${what}: '${target}' has ${_n} optimization level(s) on its command line (${_levels}), expected ${count}")
    endif()
  endfunction()

  _sdb_run(OFF ON _sdb_dir_off _sdb_configure_off _sdb_build_off)
  _sdb_run(ON ON _sdb_dir_on _sdb_configure_on _sdb_build_on)

  if(NOT _sdb_multi_config AND NOT CMAKE_GENERATOR MATCHES "^Visual Studio")
    # Without the call: CMake's default, then the level (and the default alone
    # for a target that is not configured).
    _sdb_expect_levels("${_sdb_dir_off}" level 2 "no call")
    _sdb_expect_levels("${_sdb_dir_off}" plain 1 "no call")
    # With it: the level of the target is the only one, and a target nobody
    # configured has none.
    _sdb_expect_levels("${_sdb_dir_on}" level 1 "with the call")
    _sdb_expect_levels("${_sdb_dir_on}" plain 0 "with the call")
  endif()

  # cl.exe: /O2 of the default, then /O1 of STANDARD. The Visual Studio
  # generator folds both into one project setting (Optimization), so cl.exe
  # gets a single level there and never warns.
  _ct_increment()
  if(MSVC AND NOT CMAKE_CXX_COMPILER_ID STREQUAL "Clang")
    if(NOT CMAKE_GENERATOR MATCHES "^Visual Studio"
        AND NOT "${_sdb_build_off}" MATCHES "D9025")
      _ct_fail("cl.exe did not warn D9025 for /O2 then /O1 without the call:\n${_sdb_build_off}")
    endif()
    if("${_sdb_build_on}" MATCHES "D9025")
      _ct_fail("cl.exe warns D9025 although the default level was removed:\n${_sdb_build_on}")
    endif()
  endif()

  # print_build_info names the level that is applied to the target; without a
  # target it reads the directory's flags, and says where the level is when the
  # call took it away.
  _ct_increment()
  if(NOT "${_sdb_configure_off}" MATCHES "Release Optimization: Enabled")
    string(REGEX MATCH "Release Optimization: [^\n]*" _sdb_line "${_sdb_configure_off}")
    _ct_fail("print_build_info() without the call: expected 'Enabled', got '${_sdb_line}'")
  endif()
  _ct_increment()
  if(NOT "${_sdb_configure_on}" MATCHES "Release Optimization: Not explicitly set\n")
    string(REGEX MATCH "Release Optimization: [^\n]*" _sdb_line "${_sdb_configure_on}")
    _ct_fail("print_build_info() with the call: expected 'Not explicitly set', got '${_sdb_line}'")
  endif()
  _ct_increment()
  if(NOT "${_sdb_configure_on}" MATCHES "Release Optimization: ${_sdb_level_flag} \\(level\\)")
    string(REGEX MATCH "Release Optimization: [^\n]*" _sdb_line "${_sdb_configure_on}")
    _ct_fail("print_build_info: expected 'Release Optimization: ${_sdb_level_flag} (level)', got '${_sdb_line}'")
  endif()
endif()

file(REMOVE_RECURSE
  "${CMAKE_CURRENT_BINARY_DIR}/_ct_strip_default_optimization_OFF"
  "${CMAKE_CURRENT_BINARY_DIR}/_ct_strip_default_optimization_ON")
