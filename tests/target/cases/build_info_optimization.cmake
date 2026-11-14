# The optimization level the build info reports is the one the compiler is
# really given (utils/GenerateBuildInfo.cmake). Runs with the real compiler of
# this configure and its own default flags (GCC and Clang: -O3 in Release,
# MSVC and clang-cl: /O2), so it reproduces a target whose PORTABLE level comes
# after the -O3 of CMAKE_CXX_FLAGS_RELEASE. Runs before any case simulates
# another platform.

include("${_module_root}/optimizations/OptimizationLevelConfig.cmake")
include("${_module_root}/utils/GenerateBuildInfo.cmake")

get_property(_bio_multi_config GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
set(_bio_tmp "${CMAKE_CURRENT_BINARY_DIR}/_ct_build_info_optimization")
file(REMOVE_RECURSE "${_bio_tmp}")
file(MAKE_DIRECTORY "${_bio_tmp}")

if(MSVC)
  set(_bio_known TRUE)
  set(_bio_flag_portable "/O2")
  set(_bio_flag_standard "/O1")
  set(_bio_flag_aggressive "/Ox")
  set(_bio_flag_maximum "/O2")
  set(_bio_flag_minsize "/O1")
  set(_bio_flag_debug "/Od")
  set(_bio_flag_relwithdebinfo "/O1")
  set(_bio_flag_minsizerel "/O1")
elseif(CMAKE_CXX_COMPILER_ID MATCHES "^(GNU|Clang|AppleClang)$")
  set(_bio_known TRUE)
  set(_bio_flag_portable "-O2")
  set(_bio_flag_standard "-O1")
  set(_bio_flag_aggressive "-O3")
  set(_bio_flag_maximum "-O3")
  set(_bio_flag_minsize "-Os")
  set(_bio_flag_debug "-O0")
  set(_bio_flag_relwithdebinfo "-Og")
  set(_bio_flag_minsizerel "-Os")
else()
  set(_bio_known FALSE)
endif()

if(NOT _bio_known)
  message(STATUS "build_info_optimization: skipped (compiler ${CMAKE_CXX_COMPILER_ID})")
else()
  # The text report of the CMake-native path (no Python): its
  # "Optimization Level" was a guess from the build type (-O3 for Release on
  # GCC and Clang, /O2 for MSVC) and ignored what was applied. STANDARD is
  # /O1 or -O1, PORTABLE is -O2 (GCC and Clang): both differ from the guess.
  function(_bio_native_report level out_var)
    new_test_target(_bio_target)
    configure_optimization_level(${_bio_target} LEVEL ${level}
      DEBUG_SYMBOLS OFF CXX_STDLIB DEFAULT)
    set(CMAKE_BUILD_TYPE "Release")
    set(GBINFO_PYTHON_EXECUTABLE "")
    set(_file "${_bio_tmp}/native_${level}.txt")
    generate_build_info_file(${_bio_target} "${_file}")
    if(NOT EXISTS "${_file}")
      _ct_fail("generate_build_info_file wrote no '${_file}'")
    endif()
    file(READ "${_file}" _text)
    set(${out_var} "${_text}" PARENT_SCOPE)
  endfunction()

  function(_bio_expect_native_level level expected)
    _ct_increment()
    _bio_native_report(${level} _text)
    if(_bio_multi_config)
      # A multi-config generator has no CMAKE_BUILD_TYPE: every configuration.
      set(_regex "Optimization Level: [^\n]*Release: ${expected}(,|\n)")
    else()
      set(_regex "Optimization Level: ${expected}\n")
    endif()
    if(NOT _text MATCHES "${_regex}")
      string(REGEX MATCH "Optimization Level: [^\n]*" _line "${_text}")
      _ct_fail("native build info of level ${level}: expected '${expected}' in Release, got '${_line}'")
    endif()
  endfunction()

  _bio_expect_native_level(PORTABLE "${_bio_flag_portable}")
  _bio_expect_native_level(STANDARD "${_bio_flag_standard}")

  # The same for the context the Python generator reads, and its report.
  function(_bio_expect_context level expected)
    new_test_target(_bio_target)
    configure_optimization_level(${_bio_target} LEVEL ${level}
      DEBUG_SYMBOLS OFF CXX_STDLIB DEFAULT)
    set(CMAKE_BUILD_TYPE "Release")
    set(_ctx "${_bio_tmp}/context_${level}.json")
    _gbinfo_write_context_json(${_bio_target} "${_ctx}")
    file(READ "${_ctx}" _json)
    _ct_increment()
    if(NOT _json MATCHES "\"opt_applied\": {[^}]*\"Release\": \"${expected}\"")
      string(REGEX MATCH "\"opt_applied\": [^\n]*" _line "${_json}")
      _ct_fail("context of level ${level}: expected Release '${expected}', got '${_line}'")
    endif()
    if(NOT GBINFO_PYTHON_EXECUTABLE)
      return()
    endif()
    foreach(_format json txt)
      set(_report "${_bio_tmp}/report_${level}.${_format}")
      _gbinfo_call_python(${_bio_target} "${_report}" ${_format} "${_ctx}" "" _ok)
      _ct_increment()
      if(NOT _ok OR NOT EXISTS "${_report}")
        _ct_fail("GenerateBuildInfo.py wrote no ${_format} report for level ${level}")
      endif()
      file(READ "${_report}" _text)
      _ct_increment()
      if(_format STREQUAL "json")
        set(_regex "\"applied\": {[^}]*\"Release\": \"${expected}\"")
      else()
        set(_regex "Applied Level \\(Release\\) +${expected}\n")
      endif()
      if(NOT _text MATCHES "${_regex}")
        _ct_fail("${_format} report of level ${level}: no Release '${expected}'")
      endif()
    endforeach()
  endfunction()

  _bio_expect_context(PORTABLE "${_bio_flag_portable}")
  _bio_expect_context(STANDARD "${_bio_flag_standard}")

  # The level of each LEVEL in each configuration, with this compiler's own
  # CMAKE_CXX_FLAGS_<CONFIG> defaults still in place.
  foreach(_bio_level IN ITEMS PORTABLE STANDARD AGGRESSIVE MAXIMUM MINSIZE)
    string(TOLOWER "${_bio_level}" _bio_key)
    new_test_target(t)
    configure_optimization_level(${t} LEVEL ${_bio_level}
      DEBUG_SYMBOLS OFF CXX_STDLIB DEFAULT)
    expect_applied_optimization(${t} Release "${_bio_flag_${_bio_key}}")
    expect_applied_optimization(${t} Debug "${_bio_flag_debug}")
    expect_applied_optimization(${t} RelWithDebInfo "${_bio_flag_relwithdebinfo}")
    expect_applied_optimization(${t} MinSizeRel "${_bio_flag_minsizerel}")
  endforeach()

  # What the POST_BUILD script reads: save_target_properties writes the
  # applied levels with the other properties, and the file brings them back.
  function(_bio_expect_saved level expected)
    new_test_target(_bio_target)
    configure_optimization_level(${_bio_target} LEVEL ${level}
      DEBUG_SYMBOLS OFF CXX_STDLIB DEFAULT)
    set(CMAKE_BUILD_TYPE "Release")
    set(_props "${_bio_tmp}/props_${level}.cmake")
    save_target_properties(${_bio_target} "${_props}")
    file(READ "${_props}" _text)
    _ct_increment()
    if(NOT _text MATCHES "set\\(APPLIED_OPTIMIZATION \"[^\"]*Release=${expected}[;\"]")
      string(REGEX MATCH "set\\(APPLIED_OPTIMIZATION [^\n]*" _line "${_text}")
      _ct_fail("saved properties of level ${level}: expected Release '${expected}', got '${_line}'")
    endif()
    # The saved list is what the target says now.
    get_applied_optimization_levels(${_bio_target} _live)
    include("${_props}")
    _ct_increment()
    if(NOT "${APPLIED_OPTIMIZATION}" STREQUAL "${_live}")
      _ct_fail("saved '${APPLIED_OPTIMIZATION}' differs from '${_live}'")
    endif()
  endfunction()

  _bio_expect_saved(PORTABLE "${_bio_flag_portable}")
  _bio_expect_saved(STANDARD "${_bio_flag_standard}")

  # A target nobody configured is built with the default of its directory.
  new_test_target(t)
  if(MSVC)
    expect_applied_optimization(${t} Release "/O2")
  else()
    expect_applied_optimization(${t} Release "-O3")
  endif()

  # The list of a single-config generator is its build type, of a multi-config
  # generator all its configurations.
  new_test_target(t)
  configure_optimization_level(${t} DEBUG_SYMBOLS OFF CXX_STDLIB DEFAULT)
  _ct_increment()
  set(CMAKE_BUILD_TYPE "Release")
  get_applied_optimization_levels(${t} _bio_pairs)
  if(_bio_multi_config)
    set(_bio_want "${CMAKE_CONFIGURATION_TYPES}")
    list(LENGTH _bio_pairs _bio_n)
    list(LENGTH _bio_want _bio_m)
    if(NOT _bio_n EQUAL _bio_m)
      _ct_fail("multi-config pairs '${_bio_pairs}' for configurations '${_bio_want}'")
    endif()
    list(FIND _bio_pairs "Release=${_bio_flag_portable}" _bio_at)
    if(_bio_at EQUAL -1)
      _ct_fail("multi-config pairs '${_bio_pairs}' lack Release=${_bio_flag_portable}")
    endif()
  elseif(NOT "${_bio_pairs}" STREQUAL "Release=${_bio_flag_portable}")
    _ct_fail("single-config pairs '${_bio_pairs}', expected Release=${_bio_flag_portable}")
  endif()
  unset(CMAKE_BUILD_TYPE)
endif()

file(REMOVE_RECURSE "${_bio_tmp}")
