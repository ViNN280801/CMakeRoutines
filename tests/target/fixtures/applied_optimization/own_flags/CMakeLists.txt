# A directory with its own CMAKE_CXX_FLAGS_RELEASE (see cases/applied_optimization.cmake).
project(ScopedBuildInfo VERSION 9 LANGUAGES NONE)
set(CMAKE_CXX_FLAGS_RELEASE "${AO_SUBDIR_FLAGS}")
add_library(ao_own_flags STATIC "${AO_SUBDIR_SOURCE}")

# The parent can see these consumers but not their imported dependency.
add_library(Pkg::nested INTERFACE IMPORTED)
set_target_properties(Pkg::nested PROPERTIES INTERFACE_COMPILE_OPTIONS "-O1")
foreach(_name IN ITEMS direct conditional)
  add_library(ao_${_name} STATIC "${AO_SUBDIR_SOURCE}")
  target_compile_options(ao_${_name} PRIVATE -O2)
endforeach()
target_link_libraries(ao_direct PRIVATE Pkg::nested)
target_link_libraries(ao_conditional PRIVATE "$<TARGET_NAME_IF_EXISTS:Pkg::nested>")
expect_applied_optimization(ao_direct Release "-O1")
expect_applied_optimization(ao_conditional Release "-O1")
