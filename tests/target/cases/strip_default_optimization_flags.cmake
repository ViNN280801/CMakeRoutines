# strip_default_optimization_flags (optimizations/OptimizationLevelConfig.cmake)
# on targets: what a target is built with after the call, and which directories
# the call reaches. The compilers are simulated (GCC); cases/strip_default_
# optimization_flags_build.cmake checks the real command lines.
include("${_module_root}/optimizations/OptimizationLevelConfig.cmake")
include("${_module_root}/utils/GenerateBuildInfo.cmake")

# The flags and the cache of the real compiler come back at the end: the cases
# after this one read them.
foreach(_sd_var CMAKE_CXX_FLAGS CMAKE_CXX_FLAGS_DEBUG CMAKE_CXX_FLAGS_RELEASE
    CMAKE_CXX_FLAGS_RELWITHDEBINFO CMAKE_CXX_FLAGS_MINSIZEREL)
  set(_sd_saved_${_sd_var} "${${_sd_var}}")
endforeach()
set(_sd_saved_cache_release "$CACHE{CMAKE_CXX_FLAGS_RELEASE}")

macro(_sd_gnu_defaults)
  set(CMAKE_CXX_FLAGS "")
  set(CMAKE_CXX_FLAGS_DEBUG "-g")
  set(CMAKE_CXX_FLAGS_RELEASE "-O3 -DNDEBUG")
  set(CMAKE_CXX_FLAGS_RELWITHDEBINFO "-O2 -g -DNDEBUG")
  set(CMAKE_CXX_FLAGS_MINSIZEREL "-Os -DNDEBUG")
endmacro()

simulate_platform(FALSE FALSE TRUE FALSE "GNU" "GNU")
_sd_gnu_defaults()

# --- The target of the asking directory: before the call it has CMake's level,
# --- after it only the level it was configured with.
new_test_target(t_plain)
new_test_target(t_level)
configure_optimization_level(${t_level} LEVEL PORTABLE DEBUG_SYMBOLS OFF)
expect_applied_optimization(${t_plain} Release "-O3")
expect_applied_optimization(${t_plain} RelWithDebInfo "-O2")
expect_applied_optimization(${t_level} Release "-O2")

# --- A subdirectory added before the call keeps what it had; one added after
# --- it has the stripped flags; one that sets its own flags keeps them. Each has
# --- a source directory of its own (CMake finds a directory by its path).
function(_sd_add_library_directory name own_flags)
  set(_dir "${CMAKE_CURRENT_BINARY_DIR}/_ct_strip_default_${name}")
  file(MAKE_DIRECTORY "${_dir}")
  set(_text "")
  if(NOT "${own_flags}" STREQUAL "")
    set(_text "set(CMAKE_CXX_FLAGS_RELEASE \"${own_flags}\")\n")
  endif()
  file(WRITE "${_dir}/CMakeLists.txt"
    "${_text}add_library(sd_${name} STATIC \"${_CT_DUMMY_SRC}\")\n")
  add_subdirectory("${_dir}" "${_dir}/build")
endfunction()

_sd_add_library_directory(before "")
strip_default_optimization_flags(LANGUAGES CXX)
_sd_add_library_directory(after "")
_sd_add_library_directory(own "-O1 -DNDEBUG")

expect_applied_optimization(sd_before Release "-O3")
expect_applied_optimization(sd_after Release "")
expect_applied_optimization(sd_after RelWithDebInfo "")
expect_applied_optimization(sd_own Release "-O1")

# The asking directory: nothing but the level of the target is left.
expect_applied_optimization(${t_plain} Release "")
expect_applied_optimization(${t_plain} RelWithDebInfo "")
expect_applied_optimization(${t_plain} MinSizeRel "")
expect_applied_optimization(${t_plain} Debug "")
expect_applied_optimization(${t_level} Release "-O2")
expect_applied_optimization(${t_level} RelWithDebInfo "-Og")
expect_applied_optimization(${t_level} MinSizeRel "-Os")
expect_applied_optimization(${t_level} Debug "-O0")
# The other flags of the defaults stay.
_ct_increment()
if(NOT "${CMAKE_CXX_FLAGS_RELEASE}" STREQUAL "-DNDEBUG"
    OR NOT "${CMAKE_CXX_FLAGS_RELWITHDEBINFO}" STREQUAL "-g -DNDEBUG")
  _ct_fail("after the call: Release '${CMAKE_CXX_FLAGS_RELEASE}', RelWithDebInfo '${CMAKE_CXX_FLAGS_RELWITHDEBINFO}'")
endif()

# --- A value of the user in the cache: its other flags stay, the cache is not
# --- changed (the variable of the directory shadows it).
unset(CMAKE_CXX_FLAGS_RELEASE)
set(CMAKE_CXX_FLAGS_RELEASE "-O3 -march=native -DNDEBUG" CACHE STRING "" FORCE)
strip_default_optimization_flags(LANGUAGES CXX CONFIGS Release)
_ct_increment()
if(NOT "${CMAKE_CXX_FLAGS_RELEASE}" STREQUAL "-march=native -DNDEBUG")
  _ct_fail("a user value in the cache became '${CMAKE_CXX_FLAGS_RELEASE}'")
endif()
_ct_increment()
if(NOT "$CACHE{CMAKE_CXX_FLAGS_RELEASE}" STREQUAL "-O3 -march=native -DNDEBUG")
  _ct_fail("the cache entry was changed to '$CACHE{CMAKE_CXX_FLAGS_RELEASE}'")
endif()
unset(CMAKE_CXX_FLAGS_RELEASE)
set(CMAKE_CXX_FLAGS_RELEASE "${_sd_saved_cache_release}" CACHE STRING "" FORCE)

# --- MSVC: /Ob (inlining) after the strip is what it was before. CMake's
# --- RelWithDebInfo and MinSizeRel flags carry /Ob1, which stayed in effect
# --- behind the level's /O1 (/O1 alone implies /Ob2): configure_optimization_level
# --- spells it out. The effective /Ob of a configuration is the last explicit
# --- one, else the one the last level implies (/O1 /O2 /Ox: 2, /Od: 0).
function(_sd_effective_ob flags options out_var)
  separate_arguments(_tokens WINDOWS_COMMAND "${flags}")
  list(APPEND _tokens ${options})
  set(_explicit "")
  set(_implied "")
  foreach(_token IN LISTS _tokens)
    if(_token MATCHES "^/Ob([0-3])$")
      set(_explicit "${CMAKE_MATCH_1}")
    elseif(_token MATCHES "^/(O1|O2|Ox)$")
      set(_implied 2)
    elseif(_token STREQUAL "/Od")
      set(_implied 0)
    endif()
  endforeach()
  if("${_explicit}" STREQUAL "")
    set(${out_var} "${_implied}" PARENT_SCOPE)
  else()
    set(${out_var} "${_explicit}" PARENT_SCOPE)
  endif()
endfunction()

foreach(_sd_id IN ITEMS MSVC Clang)
  foreach(_sd_level IN ITEMS PORTABLE STANDARD AGGRESSIVE MAXIMUM MINSIZE)
    simulate_platform(TRUE FALSE FALSE TRUE "${_sd_id}" "${_sd_id}")
    set(CMAKE_CXX_FLAGS "/DWIN32 /D_WINDOWS /GR /EHsc")
    set(_sd_defaults_Debug "/Zi /Ob0 /Od /RTC1")
    set(_sd_defaults_Release "/O2 /Ob2 /DNDEBUG")
    set(_sd_defaults_RelWithDebInfo "/Zi /O2 /Ob1 /DNDEBUG")
    set(_sd_defaults_MinSizeRel "/O1 /Ob1 /DNDEBUG")
    new_test_target(t)
    configure_optimization_level(${t} LEVEL ${_sd_level} DEBUG_SYMBOLS OFF)
    get_target_property(_sd_raw ${t} COMPILE_OPTIONS)
    foreach(_sd_config IN ITEMS Debug Release RelWithDebInfo MinSizeRel)
      _gbinfo_evaluate_options("${_sd_raw}" ${_sd_config} CXX _sd_options)
      # before: CMake's flags, then the options
      _sd_effective_ob("${CMAKE_CXX_FLAGS} ${_sd_defaults_${_sd_config}}" "${_sd_options}" _sd_before)
      # after: the flags without the level, then the options
      _opt_lvl_strip_flags("${_sd_defaults_${_sd_config}}" _sd_stripped _sd_removed)
      _sd_effective_ob("${CMAKE_CXX_FLAGS} ${_sd_stripped}" "${_sd_options}" _sd_after)
      _ct_increment()
      if("${_sd_after}" STREQUAL "" OR NOT "${_sd_after}" STREQUAL "${_sd_before}")
        _ct_fail("${_sd_id} ${_sd_level} ${_sd_config}: /Ob was '${_sd_before}' before the strip, '${_sd_after}' after it")
      endif()
    endforeach()
    # The two configurations that keep /Ob1 say so themselves.
    expect_compile_option(${t} "CONFIG:RelWithDebInfo>:/Ob1")
    expect_compile_option(${t} "CONFIG:MinSizeRel>:/Ob1")
  endforeach()
endforeach()

foreach(_sd_var CMAKE_CXX_FLAGS CMAKE_CXX_FLAGS_DEBUG CMAKE_CXX_FLAGS_RELEASE
    CMAKE_CXX_FLAGS_RELWITHDEBINFO CMAKE_CXX_FLAGS_MINSIZEREL)
  set(${_sd_var} "${_sd_saved_${_sd_var}}")
endforeach()
