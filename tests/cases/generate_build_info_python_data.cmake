# Python collector and writer edge cases need no compiler or live repository.
include("${MODULE_ROOT}/utils/GenerateBuildInfo.cmake")
if(NOT GBINFO_PYTHON_EXECUTABLE)
  message(STATUS "generate_build_info_python_data: no Python 3.8+")
  return()
endif()
execute_process(
  COMMAND "${GBINFO_PYTHON_EXECUTABLE}" -B
    "${CMAKE_CURRENT_LIST_DIR}/generate_build_info_python_data.py"
  RESULT_VARIABLE _rc OUTPUT_VARIABLE _out ERROR_VARIABLE _err)
if(NOT _rc EQUAL 0)
  message(FATAL_ERROR "Python build-info checks failed (${_rc})\n${_out}${_err}")
endif()
