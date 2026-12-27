# The helpers of utils/GenerateBuildInfo.cmake that find the optimization flag
# a target is really built with: the COMPILE_OPTIONS list is evaluated for one
# configuration, and the last optimization flag of the command line wins.

include("${MODULE_ROOT}/utils/GenerateBuildInfo.cmake")

function(_expect_options name raw config lang expected)
  _gbinfo_evaluate_options("${raw}" "${config}" "${lang}" _got)
  if(NOT "${_got}" STREQUAL "${expected}")
    message(FATAL_ERROR
      "${name}: for '${config}' (${lang}) expected '${expected}', got '${_got}'")
  endif()
endfunction()

function(_expect_last name expected)
  _gbinfo_last_optimization_flag(_got ${ARGN})
  if(NOT "${_got}" STREQUAL "${expected}")
    message(FATAL_ERROR
      "${name}: expected '${expected}', got '${_got}' (flags: ${ARGN})")
  endif()
endfunction()

# The level of a flag list: the flags of the directory (<before>), then the
# options <raw> evaluated for <config> and <lang>.
function(_expect_level name before raw config lang expected)
  _gbinfo_evaluate_options("${raw}" "${config}" "${lang}" _options)
  _gbinfo_last_optimization_flag(_got ${before} ${_options})
  if(NOT "${_got}" STREQUAL "${expected}")
    message(FATAL_ERROR
      "${name}: for '${config}' (${lang}) expected level '${expected}', got "
      "'${_got}' (options: ${_options})")
  endif()
endfunction()

set(_unknown_level "@GBINFO_UNKNOWN_LEVEL@")

# --- COMPILE_OPTIONS as CMake stores them: the ';' of a generator expression
# --- stays inside it, and the property is one list.
set(_opts "$<$<CONFIG:Release>:/O2;/Oi;/Ot;/DNDEBUG>;/Zi;$<$<CONFIG:Debug>:/Od>")
_expect_options("release" "${_opts}" Release CXX "/O2;/Oi;/Ot;/DNDEBUG;/Zi")
_expect_options("debug" "${_opts}" Debug CXX "/Zi;/Od")
_expect_options("other config" "${_opts}" MinSizeRel CXX "/Zi")
_expect_options("no config" "${_opts}" "" CXX "/Zi")
_expect_options("case of the config" "${_opts}" release CXX "/O2;/Oi;/Ot;/DNDEBUG;/Zi")

# A list of configurations and the NOT form.
set(_opts "$<$<CONFIG:Debug,RelWithDebInfo>:-g;-O0>;$<$<NOT:$<CONFIG:Debug>>:-O2>")
_expect_options("list" "${_opts}" RelWithDebInfo CXX "-g;-O0;-O2")
_expect_options("list, debug" "${_opts}" Debug CXX "-g;-O0")
_expect_options("list, release" "${_opts}" Release CXX "-O2")
_expect_options("not, no config" "${_opts}" "" CXX "-O2")

# Language and compiler id, nested.
set(_opts "$<$<COMPILE_LANGUAGE:CXX>:-O1>;$<$<COMPILE_LANGUAGE:C>:-O3>")
_expect_options("language cxx" "${_opts}" Release CXX "-O1")
_expect_options("language c" "${_opts}" Release C "-O3")
set(CMAKE_CXX_COMPILER_ID "GNU")
set(CMAKE_C_COMPILER_ID "GNU")
set(_opts "$<$<CXX_COMPILER_ID:GNU,Clang>:-fa>;$<$<CXX_COMPILER_ID:MSVC>:/fb>")
_expect_options("compiler id" "${_opts}" Release CXX "-fa")
set(_opts "$<$<CONFIG:Release>:$<$<COMPILE_LANGUAGE:CXX>:-O2;-g>>;-Wall")
_expect_options("nested" "${_opts}" Release CXX "-O2;-g;-Wall")
_expect_options("nested, other config" "${_opts}" Debug CXX "-Wall")

# --- The expressions that decide an optimization flag in real projects.
_expect_options("if, release" "$<IF:$<CONFIG:Release>,-O1,-Os>" Release CXX "-O1")
_expect_options("if, debug" "$<IF:$<CONFIG:Release>,-O1,-Os>" Debug CXX "-Os")
_expect_options("if, nested in a condition"
  "$<$<CONFIG:Release>:$<IF:1,-O1,-Os>>" Release CXX "-O1")
set(_opts "$<$<AND:$<CONFIG:Release>,$<COMPILE_LANGUAGE:CXX>>:-O1>")
_expect_options("and" "${_opts}" Release CXX "-O1")
_expect_options("and, language" "${_opts}" Release C "")
_expect_options("and, config" "${_opts}" Debug CXX "")
set(_opts "$<$<OR:$<CONFIG:Debug>,$<CONFIG:Release>>:-O1>")
_expect_options("or" "${_opts}" Release CXX "-O1")
_expect_options("or, none" "${_opts}" MinSizeRel CXX "")
set(_opts "$<$<COMPILE_LANG_AND_ID:CXX,GNU,Clang>:-O1>")
_expect_options("lang and id" "${_opts}" Release CXX "-O1")
_expect_options("lang and id, other language" "${_opts}" Release C "")
set(CMAKE_CXX_COMPILER_ID "MSVC")
_expect_options("lang and id, other id" "${_opts}" Release CXX "")
set(CMAKE_CXX_COMPILER_ID "GNU")
_expect_options("bool on" "$<$<BOOL:ON>:-O1>" Release CXX "-O1")
_expect_options("bool off" "$<$<BOOL:OFF>:-O1>" Release CXX "")
_expect_options("bool empty" "$<$<BOOL:>:-O1>" Release CXX "")
_expect_options("bool nested" "$<$<CONFIG:Release>:$<$<BOOL:1>:-O1>>" Release CXX "-O1")
_expect_options("strequal" "$<$<STREQUAL:$<CONFIG>,Release>:-O1>" Release CXX "-O1")
_expect_options("strequal, other" "$<$<STREQUAL:$<CONFIG>,Release>:-O1>" Debug CXX "")
_expect_options("not" "$<$<NOT:$<BOOL:0>>:-O1>" Release CXX "-O1")
_expect_options("two in one item"
  "$<$<CONFIG:Debug>:-O0>$<$<CONFIG:Release>:-O1>" Release CXX "-O1")
_expect_options("two in one item, debug"
  "$<$<CONFIG:Debug>:-O0>$<$<CONFIG:Release>:-O1>" Debug CXX "-O0")
_expect_options("shell" "SHELL:-O1 -DX=1" Release CXX "-O1;-DX=1")
_expect_options("shell, in a condition"
  "$<$<CONFIG:Release>:SHELL:-O1 -DX=1>" Release CXX "-O1;-DX=1")
_expect_options("comma" "$<$<CONFIG:Release>:-DA=1$<COMMA>2>;-O1" Release CXX "-DA=1,2;-O1")
_expect_options("angle-r" "$<$<CONFIG:Release>:-DA=$<ANGLE-R>>;-O1" Release CXX "-DA=>;-O1")
_expect_options("build interface" "$<BUILD_INTERFACE:-O1>$<INSTALL_INTERFACE:-O3>" Release CXX "-O1")
_expect_options("semicolon" "$<$<CONFIG:Release>:-O1$<SEMICOLON>-Os>" Release CXX "-O1;-Os")
_expect_level("escaped semicolon in a definition" "-O2" [=[-DVALUE=x\;-Os]=] Release CXX "-O2")
_expect_options("empty list" "" Release CXX "")

# --- What cannot be evaluated: the item is dropped when it names no
# --- optimization flag, and marked when it does.
set(_opts "$<$<TARGET_PROPERTY:x,y>:-fPIC>;-O1")
_expect_options("unknown without a level" "${_opts}" Release CXX "-O1")
set(_opts "$<$<TARGET_PROPERTY:x,y>:-O1>")
_expect_options("unknown with a level" "${_opts}" Release CXX "${_unknown_level}")
_expect_options("unknown, branch not taken"
  "$<IF:1,-O1,$<TARGET_PROPERTY:x,y>>" Release CXX "-O1")
_expect_options("unknown, condition false"
  "$<$<CONFIG:Debug>:$<TARGET_PROPERTY:x,y>>" Release CXX "")
_expect_options("unknown in a branch taken"
  "$<IF:1,$<TARGET_PROPERTY:x,y>,-Os>" Release CXX "${_unknown_level}")

# The level that results: the last flag that is known, and '?' when something
# that cannot be evaluated may follow it.
_expect_level("unknown after a known level" "-O3;-DNDEBUG"
  "$<$<TARGET_PROPERTY:x,y>:-O1>" Release CXX "-O3?")
_expect_level("unknown before a known level" "-O3;-DNDEBUG"
  "$<$<TARGET_PROPERTY:x,y>:-O1>;-O2" Release CXX "-O2")
_expect_level("unknown, nothing known" ""
  "$<$<TARGET_PROPERTY:x,y>:-O1>" Release CXX "?")
_expect_level("unknown, no level in it" "-O3"
  "$<$<TARGET_PROPERTY:x,y>:-fPIC>" Release CXX "-O3")
_expect_level("if decides" "-O3" "$<IF:$<CONFIG:Release>,-O1,-Os>" Release CXX "-O1")
_expect_level("if decides, debug" "-O3" "$<IF:$<CONFIG:Release>,-O1,-Os>" Debug CXX "-Os")
_expect_level("an expression that is false leaves the flag before" "-O3"
  "$<$<CONFIG:Debug>:-O1>" Release CXX "-O3")

# BOOL: the constants in any case, the suffix -NOTFOUND as it is.
_expect_options("bool, lower case -notfound" "$<$<BOOL:x-notfound>:-O1>" Release CXX "-O1")
_expect_options("bool, -NOTFOUND" "$<$<BOOL:x-NOTFOUND>:-O1>" Release CXX "")
_expect_options("bool, off in any case" "$<$<BOOL:Off>:-O1>" Release CXX "")
_expect_options("bool, ignore" "$<$<BOOL:ignore>:-O1>" Release CXX "")
_expect_options("bool, a word" "$<$<BOOL:yes>:-O1>" Release CXX "-O1")

# The expressions of the target names; no target exists in script mode.
_expect_options("target exists, no" "$<$<TARGET_EXISTS:nothing>:-O1>" Release CXX "")
_expect_options("target exists, not" "$<$<NOT:$<TARGET_EXISTS:nothing>>:-O1>" Release CXX "-O1")

# An expression that is never closed holds everything after it.
_expect_options("not closed, a level"
  "-O2;$<$<CONFIG:Release>:-O3;-O1" Release CXX "-O2;${_unknown_level}")
_expect_options("not closed, no level"
  "-O2;$<$<CONFIG:Release>:-fPIC;-Wall" Release CXX "-O2")
_expect_level("not closed gives a question mark" "" "-O2;$<$<CONFIG:Release>:-O3;-O1"
  Release CXX "-O2?")

# The items of a link list.
function(_expect_expanded name text expected)
  _gbinfo_expand_genex("${text}" Release CXX _got)
  if(NOT "${_got}" STREQUAL "${expected}")
    message(FATAL_ERROR "${name}: '${text}' became '${_got}', expected '${expected}'")
  endif()
endfunction()
_expect_expanded("build interface" "$<BUILD_INTERFACE:i_A>" "i_A")
_expect_expanded("install interface" "$<INSTALL_INTERFACE:i_A>" "")
_expect_expanded("link only" "$<LINK_ONLY:i_A>" "")
_expect_expanded("compile only" "$<COMPILE_ONLY:i_A>" "i_A")
_expect_expanded("target name" "$<TARGET_NAME:i_A>" "i_A")
_expect_expanded("target name if exists, no" "$<TARGET_NAME_IF_EXISTS:nothing>" "")
_expect_expanded("config" "$<$<CONFIG:Release>:i_A>" "i_A")
_expect_expanded("config, other" "$<$<CONFIG:Debug>:i_A>" "")
_expect_expanded("link library" "$<LINK_LIBRARY:WHOLE_ARCHIVE,a,b>" "a@GBINFO_SEMI@b")
_expect_expanded("unknown" "$<TARGET_OBJECTS:x>" "@GBINFO_UNKNOWN@")

# The items of a list: a ';' inside an expression does not end an item.
_gbinfo_group_items("-O2;$<$<CONFIG:Release>:-O3;-O1>;-g" _items _open)
if(NOT "${_items}" STREQUAL "-O2;$<$<CONFIG:Release>:-O3@GBINFO_SEMI@-O1>;-g" OR NOT "${_open}" STREQUAL "")
  message(FATAL_ERROR "group_items: '${_items}' open '${_open}'")
endif()
_gbinfo_group_items("-O2;$<$<CONFIG:Release>:-O3;-O1" _items _open)
if(NOT "${_items}" STREQUAL "-O2" OR NOT "${_open}" STREQUAL "$<$<CONFIG:Release>:-O3;-O1")
  message(FATAL_ERROR "group_items, not closed: '${_items}' open '${_open}'")
endif()

# CMake keeps the first of equal compile options; what could not be decided
# stays where it was.
function(_expect_unique name expected)
  _gbinfo_unique_options(_got ${ARGN})
  if(NOT "${_got}" STREQUAL "${expected}")
    message(FATAL_ERROR "${name}: expected '${expected}', got '${_got}'")
  endif()
endfunction()
_expect_unique("first of equals" "-O1;-Os" -O1 -Os -O1)
_expect_unique("no repeats" "-O1;-Os;-O2" -O1 -Os -O2)
_expect_unique("unknown stays" "-O1;${_unknown_level};-Os;${_unknown_level}"
  -O1 "${_unknown_level}" -Os -O1 "${_unknown_level}")

# --- The last optimization flag.
unset(MSVC)
unset(CMAKE_CXX_COMPILER_ID)
unset(CMAKE_C_COMPILER_ID)
_expect_last("gnu, last wins" "-O2" -O3 -DNDEBUG -O2 -fomit-frame-pointer)
_expect_last("gnu, the first is not the answer" "-Os" -O2 -Os)
_expect_last("gnu, -O alone" "-O" -O2 -O)
_expect_last("gnu, -Ofast" "-Ofast" -O3 -Ofast)
_expect_last("gnu, -Og" "-Og" -O2 -g -Og)
_expect_last("gnu, linker flag" "-O2" -O2 -Wl,-O1)
_expect_last("gnu, a definition is not a level" "-O1" -O1 -DO3 -D_O2)
_expect_last("gnu, none" "" -g -DNDEBUG -march=x86-64)
_expect_last("gnu, no flags" "")
_expect_last("gnu, unknown" "-O3?" -O3 "${_unknown_level}")
_expect_last("gnu, unknown first" "-O3" "${_unknown_level}" -O3)

set(MSVC TRUE)
set(CMAKE_CXX_COMPILER_ID "MSVC")
_expect_last("msvc, last wins" "/O1" /O2 /Ob2 /DNDEBUG /O1 /Os)
_expect_last("msvc, /Od" "/Od" /O2 /Od)
_expect_last("msvc, /Ox" "/Ox" /O2 /Ox)
_expect_last("msvc, dash form" "-O2" /O1 -O2)
_expect_last("msvc, refinements are not levels" "/O2" /O2 /Oi /Ot /Oy /Ob1 /Os)
_expect_last("msvc, none" "" /Zi /DNDEBUG)
_expect_last("msvc, combined" "/Od" /O2 /Odi)
_expect_last("msvc, combined with a level first" "/O2" /Od /O2y-)
_expect_last("msvc, /Ob after a level" "/O1" /O1 /Ob2)
# /O0 and /O3 are spellings of the Intel compilers; cl.exe has neither.
_expect_last("cl, /O3 is no level" "/O2" /O2 /O3)
_expect_last("cl, /O0 is no level" "/O2" /O2 /O0)
# clang-cl takes the GNU spellings and /clang: pass-through.
set(CMAKE_CXX_COMPILER_ID "Clang")
_expect_last("clang-cl, -O3" "-O3" /O2 -O3)
_expect_last("clang-cl, -Os" "-Os" /O2 -Os)
_expect_last("clang-cl, /clang:" "-O1" /O2 /clang:-O1)
_expect_last("clang-cl, /O2 after" "/O2" -O3 /O2)
set(CMAKE_CXX_COMPILER_ID "IntelLLVM")
_expect_last("intel, /O3" "/O3" /O2 /O3)
_expect_last("intel, /O0" "/O0" /O2 /O0)
unset(CMAKE_CXX_COMPILER_ID)
unset(MSVC)
