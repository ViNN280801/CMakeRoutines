# A project that takes the optimization level out of CMake's default flags
# (cases/strip_default_optimization_flags_build.cmake): STRIP ON calls
# strip_default_optimization_flags() before the first add_subdirectory. "level"
# gets LEVEL from configure_optimization_level, "plain" (in sub/) is not
# configured.
cmake_minimum_required(VERSION 3.16)
project(StripDefaultOptimizationFixture LANGUAGES CXX)

set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
include("${MODULE_ROOT}/optimizations/OptimizationLevelConfig.cmake")
if(NOT LEVEL)
  set(LEVEL STANDARD)
endif()

if(STRIP)
  strip_default_optimization_flags()
endif()

add_subdirectory(sub)

add_library(level STATIC lib.cpp)
configure_optimization_level(level LEVEL ${LEVEL} DEBUG_SYMBOLS OFF CXX_STDLIB DEFAULT)

if(PRINT)
  include("${MODULE_ROOT}/utils/GenerateBuildInfo.cmake")
  include("${MODULE_ROOT}/deployment/BuildInfoPrinter.cmake")
  print_build_info(TARGET level)
  print_build_info()
endif()
