# A directory with its own CMAKE_CXX_FLAGS_RELEASE (see cases/applied_optimization.cmake).
set(CMAKE_CXX_FLAGS_RELEASE "${AO_SUBDIR_FLAGS}")
add_library(ao_own_flags STATIC "${AO_SUBDIR_SOURCE}")
