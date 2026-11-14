# strip_default_optimization_flags (optimizations/OptimizationLevelConfig.cmake):
# the optimization level of CMake's default flags goes, the other flags stay.
# Script mode: the function sets normal variables of the calling scope.

include("${MODULE_ROOT}/optimizations/OptimizationLevelConfig.cmake")

function(_expect_var name variable expected)
  if(NOT "${${variable}}" STREQUAL "${expected}")
    message(FATAL_ERROR
      "${name}: ${variable} is '${${variable}}', expected '${expected}'")
  endif()
endfunction()

function(_expect_strip name flags expected)
  _opt_lvl_strip_flags("${flags}" _out _removed)
  if(NOT "${_out}" STREQUAL "${expected}")
    message(FATAL_ERROR "${name}: '${flags}' became '${_out}', expected '${expected}'")
  endif()
endfunction()

# --- GCC and Clang: the defaults of CMake.
unset(MSVC)
set(CMAKE_CXX_COMPILER_ID "GNU")
_expect_strip("release" "-O3 -DNDEBUG" "-DNDEBUG")
_expect_strip("relwithdebinfo" "-O2 -g -DNDEBUG" "-g -DNDEBUG")
_expect_strip("minsizerel" "-Os -DNDEBUG" "-DNDEBUG")
_expect_strip("debug" "-g" "-g")
_expect_strip("empty" "" "")
_expect_strip("all spellings" "-O -O0 -O1 -O2 -O3 -Os -Og -Oz -Ofast -g" "-g")
_expect_strip("user flags stay" "-O3 -march=native -DNDEBUG -fno-math-errno"
  "-march=native -DNDEBUG -fno-math-errno")
_expect_strip("not a level" "-DO3 -D_O2 -Wl,-O1 -fopenmp-simd -DNDEBUG"
  "-DO3 -D_O2 -Wl,-O1 -fopenmp-simd -DNDEBUG")
_expect_strip("the level in the middle" "-g -O2 -DNDEBUG" "-g -DNDEBUG")
_expect_strip("blanks" "  -O2   -g  " "-g")
_expect_strip("a quoted word" "-DX=\"a b\" -O2" "-DX=\"a b\"")
# The words are the shell's: a level inside quotes is part of the word, and the
# blanks inside quotes stay as they are.
_expect_strip("a level in quotes" "-DMSG=\"a -O2 b\" -O3" "-DMSG=\"a -O2 b\"")
_expect_strip("two blanks in quotes" "-DMSG=\"a  b\" -O3 -g" "-DMSG=\"a  b\" -g")
_expect_strip("single quotes" "-DMSG='a  -O2' -O1" "-DMSG='a  -O2'")
_expect_strip("a quote that is never closed" "-DMSG=\"a -O2" "-DMSG=\"a -O2")
_expect_strip("a quoted word of its own" "\"-O2\" -O3" "\"-O2\"")
_expect_strip("a gnu flag is no msvc flag" "/O2 -g" "/O2 -g")

# --- MSVC.
set(MSVC TRUE)
set(CMAKE_CXX_COMPILER_ID "MSVC")
_expect_strip("msvc release" "/O2 /Ob2 /DNDEBUG" "/DNDEBUG")
_expect_strip("msvc relwithdebinfo" "/Zi /O2 /Ob1 /DNDEBUG" "/Zi /DNDEBUG")
_expect_strip("msvc minsizerel" "/O1 /Ob1 /DNDEBUG" "/DNDEBUG")
_expect_strip("msvc debug" "/Zi /Ob0 /Od /RTC1" "/Zi /RTC1")
_expect_strip("msvc /Ox" "/Ox /Oi /Ot" "/Oi /Ot")
_expect_strip("msvc dash form" "-O2 -Ob1 /DNDEBUG" "/DNDEBUG")
_expect_strip("msvc combined" "/Odi /O2y- /Zi" "/Oi /Oy- /Zi")
_expect_strip("msvc combined with b" "/O2b2 /EHsc" "/EHsc")
_expect_strip("msvc user flags stay" "/O2 /arch:AVX2 /fp:fast /DNDEBUG"
  "/arch:AVX2 /fp:fast /DNDEBUG")
_expect_strip("msvc, the word of GNU is not removed by cl" "-Ofast -g" "-Ofast -g")
_expect_strip("msvc modifiers stay" "/Oi /Ot /Oy /Os /Og" "/Oi /Ot /Oy /Os /Og")
# /O0 and /O3 belong to the Intel compilers, not to cl.exe.
_expect_strip("cl, /O3 stays" "/O3 /O0" "/O3 /O0")
set(CMAKE_CXX_COMPILER_ID "Clang")
_expect_strip("clang-cl, gnu spelling" "/O2 -O3 -Os -DNDEBUG" "-DNDEBUG")
_expect_strip("clang-cl, /clang:" "/O2 /clang:-O1 /clang:-fno-inline" "/clang:-fno-inline")
set(CMAKE_CXX_COMPILER_ID "IntelLLVM")
_expect_strip("intel, /O3" "/O3 /O0 /O2" "")
unset(MSVC)
set(CMAKE_CXX_COMPILER_ID "GNU")

# --- The function: which variables, which scope.
set(CMAKE_C_COMPILER_ID "GNU")
set(CMAKE_CXX_FLAGS_DEBUG "-g")
set(CMAKE_CXX_FLAGS_RELEASE "-O3 -DNDEBUG")
set(CMAKE_CXX_FLAGS_RELWITHDEBINFO "-O2 -g -DNDEBUG")
set(CMAKE_CXX_FLAGS_MINSIZEREL "-Os -DNDEBUG")
set(CMAKE_CXX_FLAGS "-O1 -fPIC")
set(CMAKE_C_FLAGS_RELEASE "-O3 -DNDEBUG")
strip_default_optimization_flags(LANGUAGES CXX)
_expect_var("debug" CMAKE_CXX_FLAGS_DEBUG "-g")
_expect_var("release" CMAKE_CXX_FLAGS_RELEASE "-DNDEBUG")
_expect_var("relwithdebinfo" CMAKE_CXX_FLAGS_RELWITHDEBINFO "-g -DNDEBUG")
_expect_var("minsizerel" CMAKE_CXX_FLAGS_MINSIZEREL "-DNDEBUG")
# The flags without a configuration are the user's, and C was not asked for.
_expect_var("global flags" CMAKE_CXX_FLAGS "-O1 -fPIC")
_expect_var("other language" CMAKE_C_FLAGS_RELEASE "-O3 -DNDEBUG")
# A variable that is not defined and has nothing to strip is not made.
if(DEFINED CMAKE_CXX_FLAGS_CUSTOM)
  message(FATAL_ERROR "CMAKE_CXX_FLAGS_CUSTOM was defined by the call")
endif()
# Twice is the same as once.
strip_default_optimization_flags(LANGUAGES CXX)
_expect_var("twice" CMAKE_CXX_FLAGS_RELEASE "-DNDEBUG")

# Both languages, the configurations asked for.
set(CMAKE_CXX_FLAGS_RELEASE "-O3 -DNDEBUG")
set(CMAKE_CXX_FLAGS_RELWITHDEBINFO "-O2 -g -DNDEBUG")
set(CMAKE_C_FLAGS_RELEASE "-O3 -DNDEBUG")
set(CMAKE_C_FLAGS_RELWITHDEBINFO "-O2 -g -DNDEBUG")
strip_default_optimization_flags(LANGUAGES C CXX CONFIGS Release)
_expect_var("c release" CMAKE_C_FLAGS_RELEASE "-DNDEBUG")
_expect_var("cxx release" CMAKE_CXX_FLAGS_RELEASE "-DNDEBUG")
_expect_var("c, a config not asked for" CMAKE_C_FLAGS_RELWITHDEBINFO "-O2 -g -DNDEBUG")
_expect_var("cxx, a config not asked for" CMAKE_CXX_FLAGS_RELWITHDEBINFO "-O2 -g -DNDEBUG")
# The configuration names are matched in any case.
set(CMAKE_CXX_FLAGS_RELEASE "-O3 -DNDEBUG")
strip_default_optimization_flags(LANGUAGES CXX CONFIGS release)
_expect_var("lower case config" CMAKE_CXX_FLAGS_RELEASE "-DNDEBUG")

# Defaults: the languages that are enabled (none in script mode), so the
# configurations are not even looked at.
set(CMAKE_CXX_FLAGS_RELEASE "-O3 -DNDEBUG")
strip_default_optimization_flags()
_expect_var("no language enabled" CMAKE_CXX_FLAGS_RELEASE "-O3 -DNDEBUG")
set(CMAKE_CXX_COMPILER_LOADED TRUE)
strip_default_optimization_flags()
_expect_var("cxx enabled" CMAKE_CXX_FLAGS_RELEASE "-DNDEBUG")
_expect_var("c not enabled" CMAKE_C_FLAGS_RELWITHDEBINFO "-O2 -g -DNDEBUG")

# A configuration of your own has no level from configure_optimization_level
# (it maps four configurations): by default it keeps CMake's, with a
# multi-config generator and with a build type of its own; named in CONFIGS it
# is stripped.
set(CMAKE_CONFIGURATION_TYPES "Debug;Release;Profile")
set(CMAKE_CXX_FLAGS_PROFILE "-O2 -pg")
strip_default_optimization_flags()
_expect_var("custom config, default" CMAKE_CXX_FLAGS_PROFILE "-O2 -pg")
strip_default_optimization_flags(CONFIGS Profile)
_expect_var("custom config, named" CMAKE_CXX_FLAGS_PROFILE "-pg")
unset(CMAKE_CONFIGURATION_TYPES)
set(CMAKE_BUILD_TYPE "Checked")
set(CMAKE_CXX_FLAGS_CHECKED "-O1 -fsanitize=address")
strip_default_optimization_flags()
_expect_var("custom build type, default" CMAKE_CXX_FLAGS_CHECKED "-O1 -fsanitize=address")
strip_default_optimization_flags(CONFIGS Checked)
_expect_var("custom build type, named" CMAKE_CXX_FLAGS_CHECKED "-fsanitize=address")
unset(CMAKE_BUILD_TYPE)

# The scope: a function that calls it changes its own scope, not its caller's.
function(_strip_in_a_function)
  strip_default_optimization_flags(LANGUAGES CXX CONFIGS Minsizerel)
endfunction()
set(CMAKE_CXX_FLAGS_MINSIZEREL "-Os -DNDEBUG")
_strip_in_a_function()
_expect_var("a function of the caller" CMAKE_CXX_FLAGS_MINSIZEREL "-Os -DNDEBUG")
