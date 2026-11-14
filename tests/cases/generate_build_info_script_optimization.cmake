# The POST_BUILD run of GenerateBuildInfoScript.cmake has no target: it reads
# the properties save_target_properties wrote at configure time, and the
# CMake-native report takes the optimization level from the saved
# APPLIED_OPTIMIZATION, not from a guess by build type (Release was -O3 on GCC
# and Clang, /O2 on MSVC, whatever the target was built with).

set(_dir "${CMAKE_ROUTINES_TEST_TMP}/cmr_gbinfo_script_optimization")
file(REMOVE_RECURSE "${_dir}")
file(MAKE_DIRECTORY "${_dir}")

function(_run_script name saved_lines expected)
  _run_script_config("${name}" "" "${saved_lines}" "${expected}")
endfunction()

function(_run_script_config name build_config saved_lines expected)
  set(_props "${_dir}/${name}-props.cmake")
  set(_report "${_dir}/${name}.txt")
  # The platform lines save_target_properties writes, for the host running this.
  if(CMAKE_HOST_WIN32)
    set(_platform "set(WIN32 TRUE)\nset(MSVC TRUE)\nset(CMAKE_CXX_COMPILER_ID \"MSVC\")\n")
  else()
    set(_platform "set(UNIX TRUE)\nset(CMAKE_CXX_COMPILER_ID \"GNU\")\n")
  endif()
  file(WRITE "${_props}"
    "set(TARGET_TYPE \"STATIC_LIBRARY\")\n"
    "set(CMAKE_BUILD_TYPE \"Release\")\n"
    "${_platform}"
    "${saved_lines}")
  execute_process(
    COMMAND ${CMAKE_COMMAND}
      -Dtarget_name=probe
      -Doutput_file=${_report}
      -Dtarget_properties_file=${_props}
      -Dbuild_config=${build_config}
      -DCMAKE_SOURCE_DIR=${_dir}
      -DCMAKE_BINARY_DIR=${_dir}
      -P ${MODULE_ROOT}/utils/GenerateBuildInfoScript.cmake
    RESULT_VARIABLE _rc
    OUTPUT_VARIABLE _out
    ERROR_VARIABLE _err)
  if(NOT _rc EQUAL 0 OR NOT EXISTS "${_report}")
    message(FATAL_ERROR "${name}: the script failed (${_rc})\n${_out}${_err}")
  endif()
  file(READ "${_report}" _text)
  if(NOT _text MATCHES "Optimization Level: ([^\n]*)\n")
    message(FATAL_ERROR "${name}: no Optimization Level line in the report")
  endif()
  if(NOT "${CMAKE_MATCH_1}" STREQUAL "${expected}")
    message(FATAL_ERROR
      "${name}: Optimization Level '${CMAKE_MATCH_1}', expected '${expected}'")
  endif()
endfunction()

_run_script(one_config "set(APPLIED_OPTIMIZATION \"Release=-O2\")\n" "-O2")
_run_script(several_configs
  "set(APPLIED_OPTIMIZATION \"Debug=-O0;Release=-O2\")\n"
  "Debug: -O0, Release: -O2")
_run_script(no_flag "set(APPLIED_OPTIMIZATION \"Release=\")\n" "- (none, compiler default)")
# A multi-config build passes the configuration it builds (-Dbuild_config).
_run_script_config(built_release "Release"
  "set(APPLIED_OPTIMIZATION \"Debug=-O0;Release=-O2;Release (C)=-O1\")\n"
  "Release: -O2, Release (C): -O1")
_run_script_config(built_debug "Debug"
  "set(APPLIED_OPTIMIZATION \"Debug=-O0;Release=-O2\")\n" "-O0")
# Properties saved by an older version of the module carry no list.
_run_script(old_file "" "- (not available)")

file(REMOVE_RECURSE "${_dir}")
