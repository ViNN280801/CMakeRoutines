# The Python report carries the optimization level of the context
# (optimization.applied) and, with --build-type (what the POST_BUILD script
# passes as build_config), prints the row of that configuration only.

include("${MODULE_ROOT}/utils/GenerateBuildInfo.cmake")

if(NOT GBINFO_PYTHON_EXECUTABLE)
  message(STATUS "generate_build_info_python_applied: no Python 3.8+, nothing to check")
  return()
endif()

set(_dir "${CMAKE_ROUTINES_TEST_TMP}/cmr_gbinfo_python_applied")
file(REMOVE_RECURSE "${_dir}")
file(MAKE_DIRECTORY "${_dir}")
file(WRITE "${_dir}/context.json"
  "{\n"
  "  \"project_name\": \"probe\",\n"
  "  \"build_type\": \"\",\n"
  "  \"opt_applied\": {\"Debug\": \"-O0\", \"Release\": \"-O2\", \"Release (C)\": \"-O1\", \"MinSizeRel\": \"\"}\n"
  "}\n")

function(_report name format)
  execute_process(
    COMMAND "${GBINFO_PYTHON_EXECUTABLE}" "${MODULE_ROOT}/utils/GenerateBuildInfo.py"
      --context "${_dir}/context.json" --output "${_dir}/${name}.${format}"
      --format ${format} ${ARGN}
    RESULT_VARIABLE _rc
    OUTPUT_QUIET
    ERROR_VARIABLE _err)
  if(NOT _rc EQUAL 0 OR NOT EXISTS "${_dir}/${name}.${format}")
    message(FATAL_ERROR "${name}: GenerateBuildInfo.py failed (${_rc})\n${_err}")
  endif()
  file(READ "${_dir}/${name}.${format}" _text)
  set(_text "${_text}" PARENT_SCOPE)
endfunction()

# No configuration given (a multi-config context): every row.
_report(all txt)
foreach(_row "Applied Level \\(Debug\\) +-O0" "Applied Level \\(Release\\) +-O2"
    "Applied Level \\(Release \\(C\\)\\) +-O1" "Applied Level \\(MinSizeRel\\) +\\(none, compiler default\\)")
  if(NOT _text MATCHES "${_row}")
    message(FATAL_ERROR "all configurations: no row '${_row}' in\n${_text}")
  endif()
endforeach()

# --build-type: the configuration of the binary, and its second language. (Each
# run of GenerateBuildInfo.py collects the host and git data, which takes seconds
# on Windows: two runs in all; the data formats keep every configuration, see
# build_info_optimization.cmake.)
_report(release txt --build-type Release)
if(NOT _text MATCHES "Applied Level \\(Release\\) +-O2"
    OR NOT _text MATCHES "Applied Level \\(Release \\(C\\)\\) +-O1"
    OR _text MATCHES "Applied Level \\(Debug\\)"
    OR _text MATCHES "Applied Level \\(MinSizeRel\\)")
  message(FATAL_ERROR "--build-type Release:\n${_text}")
endif()

file(REMOVE_RECURSE "${_dir}")
