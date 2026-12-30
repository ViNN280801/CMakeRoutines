# Universal CMake Utilities

A collection of universal, reusable CMake functions and modules designed to simplify cross-platform C/C++ project configuration. This repository provides production-ready CMake utilities that work seamlessly across Windows, Linux, and macOS with support for MSVC, GCC, Clang, and Intel ICC compilers.

## Goals and Objectives

This repository aims to:

- **Eliminate boilerplate code**: Provide ready-to-use functions for common CMake tasks
- **Ensure cross-platform compatibility**: Support all major platforms and compilers out of the box
- **Promote best practices**: Implement industry-standard configurations for warnings, optimizations, testing, and deployment
- **Simplify project setup**: Enable developers to configure complex build systems with minimal effort
- **Maintain consistency**: Standardize build configurations across multiple projects

## Repository Structure

```console
cmake/
├── 3rdparty/          # Third-party library integration
├── analysis/          # Static analysis and code quality
├── core/              # Core compiler and linker configuration
├── cpp_specific/      # C++-specific features (modules, etc.)
├── dependencies/      # Dependency management
├── deployment/        # Installation, packaging, and deployment
├── optimizations/     # Performance optimizations
├── testing/           # Testing frameworks and tools
└── utils/             # Utility functions and helpers
```

## Modules Overview

### Core Configuration (`core/`)

#### `CompilerFlags.cmake`

Universal compiler flags configuration for all C/C++ compilers.

**Functions:**

- `configure_compiler_flags(<target> [STANDARD <c++_standard>] [WARNINGS <level>] ...)`

**Features:**

- C++ standard selection (C++11 through C++26)
- Configurable warning levels (OFF, LOW, MEDIUM, HIGH, PEDANTIC)
- Compiler-specific flags (MSVC, GCC, Clang, Intel)
- Cross-platform UTF-8 support

#### `LinkerFlags.cmake`

Universal linker flags configuration with LTO support.

**Functions:**

- `configure_linker_flags(<target> [LTO <ON|OFF>] [EXTRA_FLAGS <flags...>] ...)`

**Features:**

- Link-Time Optimization (LTO) configuration
- Compiler-specific linker flags
- Cross-platform symbol visibility

#### `VersionConfig.cmake`

Project version management and configuration.

**Functions:**

- `configure_version([VERSION <version>] [MAJOR <n>] [MINOR <n>] ...)`

**Features:**

- Semantic versioning support
- Automatic version generation from Git tags
- Version header generation

#### `WindowsVersionConfig.cmake`

Windows-specific version configuration and API targeting.

**Functions:**

- `configure_windows_version([TARGET_VERSION <version>] [WIN32_WINNT <value>] ...)`

**Features:**

- Windows API version targeting
- `WIN32_WINNT` and `NTDDI_VERSION` configuration
- Windows SDK version detection

#### `MsvcVcvarsConfig.cmake`

Imports the Visual Studio MSVC toolset environment into the current CMake process so Ninja or Makefile generators can compile from a normal terminal (no Developer Command Prompt). Windows host only; no-op elsewhere. Requires Visual Studio 2019+ (or Build Tools) and `vswhere`.

**Function:**

- `configure_msvc_vcvars([ARCH <arch>] [VCVARSALL <path>] [INSTALLATION_PATH <path>] [VSWHERE <path>] [PRERELEASE])`

**Call before `project()`.** After `project()`, compiler detection has already run and the function raises `FATAL_ERROR`.

**Features:**

- Discovers `vcvarsall.bat` via `vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -find **/vcvarsall.bat`
- Stable installs first; Preview (`-prerelease`) is a fallback, or the first pass when `PRERELEASE` / `MSVC_VCVARS_PRERELEASE` is on
- Default `ARCH` is the host ISA (`PROCESSOR_ARCHITEW6432` so WOW64 is not treated as x86). Raw tokens with `_` (for example `amd64_x86`) are passed through to `vcvarsall`
- True 32-bit host plus any non-`x86` vcvarsall argument is `FATAL_ERROR`
- If `VSCMD_ARG_TGT_ARCH` is already set, does not re-run `vcvarsall`; still reports status and binds tools
- Function arguments win over cache: `MSVC_VCVARSALL`, `MSVC_VS_INSTALLATION_PATH`, `MSVC_VCVARS_ARCH`, `MSVC_VSWHERE`, `MSVC_VCVARS_PRERELEASE`
- Does not generate helper `.ps1` / `.cmd` files; the STATUS log prints a `cmd /c call vcvarsall ...` analog

**Usage:**

```cmake
cmake_minimum_required(VERSION 3.16)
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(core/MsvcVcvarsConfig)
configure_msvc_vcvars()
project(MyProject LANGUAGES C CXX)
```

### C++-Specific Features (`cpp_specific/`)

#### `CppModulesConfig.cmake`

C++20 modules support configuration.

**Functions:**

- `configure_modules(<target> [ENABLE <ON|OFF>] [MODULE_DIR <directory>] ...)`
- `add_module(<target> <module_name> [SOURCES <sources...>] [INTERFACE])`

**Features:**

- C++20 modules support for MSVC, GCC, and Clang
- Header units configuration
- Automatic dependency scanning
- Module interface and implementation management

### Optimizations (`optimizations/`)

#### `OptimizationLevelConfig.cmake`

The "how fast" axis of a target: optimization level, architecture baseline, LTO, PGO, debug symbols.

**Functions:**

- `configure_optimization_level(<target> [LEVEL <PORTABLE|STANDARD|AGGRESSIVE|MAXIMUM|MINSIZE>] [ENABLE_LTO <ON|OFF>] [DEBUG_SYMBOLS <ON|OFF>] ...)`: the per-target flags (see the header of the module)
- `strip_default_optimization_flags([LANGUAGES <lang>...] [CONFIGS <config>...])`: removes the optimization level that CMake puts into `CMAKE_<LANG>_FLAGS_<CONFIG>` (`-O3`, `/O2 /Ob2`, ...), so the level of `configure_optimization_level` is the only one on a command line (without the call a configured target has CMake's level first and its own after it, and cl.exe warns D9025 for `/O1` after `/O2`)

**`strip_default_optimization_flags`:**

- Removes only the level: `-O*` for GCC, Clang and Intel; `/Od /O1 /O2 /Ox` and `/Ob<n>` for MSVC and clang-cl. `-DNDEBUG`, `-march=...`, `-g`, `/Zi` and the other words of the user stay (a word in quotes is one word), also in a value given with `-DCMAKE_CXX_FLAGS_RELEASE=...`; the cache is not changed.
- Configurations: Debug, Release, RelWithDebInfo and MinSizeRel, the ones `configure_optimization_level` has a level for. A configuration of your own (`Profile`, ...) keeps CMake's level unless it is named in `CONFIGS`, and a target then has no level in it.
- `configure_optimization_level` writes `/Ob1` for RelWithDebInfo and MinSizeRel on MSVC and clang-cl: CMake's own `/Ob1` of those two stayed in effect behind the level's `/O1` and now goes with the default, so the inlining is the same with or without the call.
- Scope: it sets normal variables of the calling directory, which a subdirectory gets when it is added. Call it from the top-level `CMakeLists.txt` before the first `add_subdirectory`; a subdirectory added earlier, or one that sets its own flags, keeps its value. A project that embeds yours with `add_subdirectory` is not affected outside the embedded directory.
- A target that `configure_optimization_level` is not called for has no optimization level in Release, RelWithDebInfo and MinSizeRel after the call: configure it as well, with the same `LEVEL`.
- One STATUS line says what was removed. `CMAKE_<LANG>_FLAGS` (no configuration) is not touched.

#### `HardwareOptimization.cmake`

Hardware-specific optimization configuration.

**Functions:**

- `configure_hardware_optimization(<target> [OPTIMIZATIONS <opt1> <opt2> ...] ...)`

**Features:**

- SIMD instruction sets (SSE, AVX, AVX2, AVX-512)
- CPU architecture targeting (march, mtune)
- Floating-point optimization modes (FAST, STRICT, PRECISE)
- Automatic optimization detection and application
- Compiler-specific optimization flags

#### `PGOConfig.cmake`

Profile-Guided Optimization (PGO) configuration.

**Functions:**

- `configure_pgo(<target> [ENABLE <ON|OFF>] [INSTRUMENT <ON|OFF>] ...)`

**Features:**

- PGO instrumentation and optimization
- Profile data collection
- Compiler-specific PGO flags (MSVC `/GL`, GCC `-fprofile-use`)

#### `PrecompiledHeadersConfig.cmake`

Precompiled headers (PCH) configuration.

**Functions:**

- `configure_precompiled_headers(<target> [HEADER <header>] [REUSE_FROM <target>] ...)`

**Features:**

- Precompiled header generation
- PCH reuse across targets
- Compiler-specific PCH support

#### `UnityBuildConfig.cmake`

Unity builds configuration for faster compilation.

**Functions:**

- `configure_unity_build(<target> [ENABLE <ON|OFF>] [BATCH_SIZE <n>] ...)`

**Features:**

- Source file batching
- Configurable batch sizes
- Compiler-specific unity build flags

### Testing (`testing/`)

#### `TestingConfig.cmake`

Testing framework configuration and integration.

**Functions:**

- `configure_testing([FRAMEWORK <framework>] [ENABLE_TESTING <ON|OFF>])`
- `add_test_executable(<target> [SOURCES <sources...>] [FRAMEWORK <framework>])`
- `discover_tests(<target> [FRAMEWORK <framework>])`

**Features:**

- Google Test integration
- Catch2 support
- Boost.Test support
- Automatic test discovery
- CTest integration

#### `SanitizersConfig.cmake`

Sanitizer configuration for runtime error detection.

**Functions:**

- `configure_sanitizers(<target> [ADDRESS <ON|OFF>] [MEMORY <ON|OFF>] [THREAD <ON|OFF>] [UNDEFINED <ON|OFF>] [LEAK <ON|OFF>] [CFI <ON|OFF>] ...)`

**Features:**

- AddressSanitizer (ASan)
- MemorySanitizer (MSan)
- ThreadSanitizer (TSan)
- UndefinedBehaviorSanitizer (UBSan)
- LeakSanitizer (LSan)
- Control Flow Integrity (CFI): `-flto=thin -fvisibility=hidden -fno-pie` (compile), `-no-pie` (link)

#### `SanitizerProfile.cmake`

Universal sanitizer profile helpers (project-agnostic; pair with `SanitizersConfig.cmake`).

**Functions:**

- `sanitizer_profile_validate(<profile> <allowed...>)`
- `sanitizer_profile_apply(<profile> PREFIX <opt_prefix> [BUILD_TESTS_VAR <var>] [PROJECT_LABEL <name>] [SKIP_IF_NO_TESTS])`
- `sanitizer_configure_global_settings(PREFIX <opt_prefix> [PROJECT_LABEL <name>] [BUILD_SHARED_LIBS_WARN <ON|OFF>])`
- `sanitizer_apply_to_target_from_options(<target> PREFIX <opt_prefix> ENABLE_VAR <cache_var>)`
- `sanitizer_build_uses_any(PREFIX <opt_prefix> OUT <var>)`

**Profiles:** `ASAN_UBSAN`, `TSAN`, `CFI`, `NONE` - sets `${PREFIX}ASAN`, `${PREFIX}UBSAN`, etc.

Project-specific wrappers (e.g. DChannel) should live **outside** this submodule under the consumer tree.

**DChannel example** (`build_support/cmake/DChannelSanitizerIntegration.cmake`):

```cmake
sanitizer_profile_apply("${DCHANNEL_TEST_SANITIZER_PROFILE}"
  PREFIX "DCHANNEL_USE_" BUILD_TESTS_VAR DCHANNEL_BUILD_TESTS PROJECT_LABEL "DChannel" SKIP_IF_NO_TESTS)
```

**Quick build (Linux, DChannel):**

```bash
./scripts/configure_sanitizer_build.sh asan-ubsan
./scripts/configure_sanitizer_build.sh tsan
./scripts/configure_sanitizer_build.sh cfi
```

Use **one profile per `CMAKE_BINARY_DIR`**. Tests compile by default; they do not run after build unless the consumer sets a run-on-build option.

#### `CoverageConfig.cmake`

Code coverage configuration.

**Functions:**

- `configure_coverage(<target> [ENABLE <ON|OFF>] [FORMAT <format>] ...)`

**Features:**

- GCC/Clang coverage flags (`--coverage`, `-fprofile-arcs`)
- MSVC coverage support
- Coverage report generation

### Analysis (`analysis/`)

#### `StaticAnalysisConfig.cmake`

Static analysis tool configuration.

**Functions:**

- `configure_static_analysis(<target> [CLANG_TIDY <ON|OFF>] [CPPCHECK <ON|OFF>] ...)`

**Features:**

- clang-tidy integration
- cppcheck integration
- Configurable check options
- Analysis report generation

#### `MaximumStandardCompliance.cmake`

**Project-agnostic** optional **verification** profile for **GCC, Clang, or AppleClang**. The module does not reference any product name; the consumer passes all policy via `maximum_standard_compliance_configure(...)`.

**Function:**

```cmake
maximum_standard_compliance_configure(
  TARGET <target>
  [CXX_STANDARD <11|14|17|20|23|26>]
  [ALLOWED_COMPILER_IDS <id> ...]          # default: GNU Clang AppleClang
  [WERROR ON|OFF]
  [PEDANTIC_ERRORS ON|OFF]
  [DEPENDENCY_WARNING_MODE STRICT|RELAX_VENDOR|RELAX_VENDOR_AND_SWITCH]
  [REQUIRE_TOPLEVEL_SOURCE_MATCH ON|OFF]
  [TOPLEVEL_SOURCE_DIR <path>]             # required if REQUIRE_TOPLEVEL_SOURCE_MATCH is ON
  [EXTRA_COMPILE_OPTIONS <opt> ...]
)
```

**`DEPENDENCY_WARNING_MODE`:**

- `STRICT` - full set including `-Wswitch-default`, `-Wswitch-enum`, `-Wsuggest-override`, `-Wuseless-cast` (GCC), `-Wunused-template` (Clang). With bundled Asio, `-Werror` typically requires either changing this mode or patching headers — **DChannel does not modify `3rdparty/` for that**.
- `RELAX_VENDOR` - drops the vendor-oriented C++ flags above; still enables switch exhaustiveness flags (may require `default` / full enum coverage in your code).
- `RELAX_VENDOR_AND_SWITCH` - also omits `-Wswitch-default` and `-Wswitch-enum` (for partial `switch`es over large enums).

**DChannel: `DCHANNEL_MAX_STANDARD_COMPLIANCE_IGNORE_DEPENDENCIES` (default ON)** — when ON, the effective mode is forced to `RELAX_VENDOR` so vendored C++ (e.g. bundled Asio) is not expected to compile under `-Wsuggest-override` / `-Wuseless-cast` / Clang `-Wunused-template` without editing third-party sources. Set OFF to honor `DCHANNEL_MAX_STANDARD_COMPLIANCE_DEPENDENCY_MODE` (e.g. `STRICT` for local experiments).

C-only dependencies are normally isolated with `SYSTEM` / `target_include_directories(... SYSTEM)`; this module does not add include paths.

**DChannel wiring (`CMakeLists.txt`):**

- Enables this module only when `DCHANNEL_MAX_STANDARD_COMPLIANCE` is ON.
- Enforces **standalone** configure itself (`CMAKE_SOURCE_DIR` must equal the DChannel tree root); not embedded in the generic `.cmake` file.
- Replaces `configure_compiler_flags(... WARNINGS HIGH ...)` on the library target - **do not** combine both on the same target.

**Cache options:**

- `DCHANNEL_MAX_STANDARD_COMPLIANCE`
- `DCHANNEL_MAX_STANDARD_COMPLIANCE_WERROR`
- `DCHANNEL_MAX_STANDARD_COMPLIANCE_PEDANTIC_ERRORS`
- `DCHANNEL_MAX_STANDARD_COMPLIANCE_IGNORE_DEPENDENCIES` (default ON: force `RELAX_VENDOR`, no `3rdparty` patches)
- `DCHANNEL_MAX_STANDARD_COMPLIANCE_DEPENDENCY_MODE` (used when ignore is OFF: `STRICT` | `RELAX_VENDOR` | `RELAX_VENDOR_AND_SWITCH`; cache default `RELAX_VENDOR`)
- `DCHANNEL_CXX_STANDARD` (used only when `CMAKE_CXX_STANDARD` is unset; allowed: 11, 14, 17, 20, 23, 26)

**Example:**

```bash
cmake -S DChannel -B build-msc -DDCHANNEL_MAX_STANDARD_COMPLIANCE=ON \
  -DDCHANNEL_MAX_STANDARD_COMPLIANCE_DEPENDENCY_MODE=RELAX_VENDOR \
  -DCMAKE_BUILD_TYPE=Debug
cmake --build build-msc
```

### Dependencies (`dependencies/`)

#### `DependenciesConfig.cmake`

Universal dependency management.

**Functions:**

- `add_dependency(<name> [METHOD <FETCH|FIND|SYSTEM>] [GIT_REPOSITORY <url>] ...)`

**Features:**

- FetchContent integration
- `find_package` wrapper
- System package detection
- Component-based dependencies
- Version management

#### `StdFilesystem.cmake`

Links the library that `std::filesystem` needs with the active toolchain, if it needs one. Before GCC 9 (libstdc++) and LLVM 9 (libc++) `std::filesystem` lives in the static `libstdc++fs.a` / `libc++fs.a`: a target that uses it compiles but does not link, and a shared library links with undefined symbols that break every executable linked against it.

**Functions:**

- `link_std_filesystem(<target> [PUBLIC|PRIVATE|INTERFACE] [COMPILE_OPTIONS <option>...])`

**Features:**

- Links a small C++17 `std::filesystem` program without a library, then with `stdc++fs`, then with `c++fs`, and links the first variant that works (`PRIVATE` by default)
- `COMPILE_OPTIONS` for flags outside `CMAKE_CXX_FLAGS` that change the standard library (`-stdlib=libc++`), used to compile and link the probe
- One cached answer per compiler and flag set; MSVC and current toolchains get nothing
- A warning, and nothing linked, when no variant links

### Deployment (`deployment/`)

#### `InstallConfig.cmake`

Installation rules configuration.

**Functions:**

- `configure_install_rules(<target> [EXECUTABLE_DEST <dir>] [LIBRARY_DEST <dir>] ...)`

**Features:**

- Executable installation
- Library installation (shared/static)
- Header installation
- Documentation installation
- CMake package configuration

#### `PackageConfig.cmake`

CPack packaging configuration.

**Functions:**

- `configure_packaging([GENERATORS <generators...>] [COMPONENTS <components...>] ...)`

**Features:**

- Multiple package generators (NSIS, DEB, RPM, ZIP, TGZ, etc.)
- Component-based packaging
- Cross-platform package creation
- Installer customization

#### `BuildInfoPrinter.cmake`

Build information printing utility.

**Functions:**

- `print_build_info()`

**Features:**

- Compiler information
- Build configuration summary
- Platform detection
- Feature flags status

#### `ToolchainRuntimeRpath.cmake`

Lets the binaries of a **build tree** find the C++ runtime of a compiler that lives outside the system paths (a GCC under `/opt` or `/usr/local`, a Clang built from source): `libstdc++` and `libgcc_s`, or `libc++`, `libc++abi` and `libunwind`. Without it the loader takes the older runtime of the system and the program stops with `GLIBCXX_3.4.32 not found` or `undefined symbol: std::__1::__hash_memory`.

**Functions:**

- `configure_toolchain_runtime_rpath(<target> [STDLIB <libstdc++|libc++>...])`
- `get_toolchain_runtime_directories(<out_var> [STDLIB <libstdc++|libc++>...])`

**Features:**

- The compiler supplies the runtime paths through `-print-file-name=<soname>` with `CMAKE_CXX_FLAGS`, including Clang's `--gcc-toolchain=` or `--gcc-install-dir=`.
- `configure_toolchain_runtime_rpath` appends them to the `BUILD_RPATH` of an executable, shared or module library, once; the installed binary keeps its `INSTALL_RPATH`
- Without `STDLIB` the library is detected like `link_compiler_runtime` does (the target's own `-stdlib=`, then the ones it links, then the global flags); GCC always uses `libstdc++`
- `get_toolchain_runtime_directories` gives the list for a project that is configured separately (`-DCMAKE_BUILD_RPATH=<dirs>`)
- Automatic for every target of a consumer: `configure_optimization_level(<target> ... TOOLCHAIN_RUNTIME_RPATH ON)` calls `configure_toolchain_runtime_rpath(<target>)` as its last step, after the `-stdlib=` choice (`CXX_STDLIB`) is on the target. The parameter is **off by default**, so a caller that does not pass it behaves as before; an explicit call on the same target adds nothing twice
- The loader searches standard library directories such as `/usr/lib`, `/usr/lib64` and `/usr/lib/x86_64-linux-gnu` without descending into every subdirectory. A compiler runtime in `/usr/lib/gcc-astra/lib64` gets its own build RUNPATH. A symlink to the same file under the same soname in a standard directory needs no extra entry.
- Nothing for MSVC, Windows (MinGW too), Cygwin, Apple, cross builds and compilers other than GCC and Clang

### Third-Party Integration (`3rdparty/`)

#### `BoostConfig.cmake`

Universal Boost C++ Libraries integration for CMake projects.

**Functions:**

- `add_boost_dependency([METHOD <FETCH|FIND|SYSTEM>] [VERSION <version>] [COMPONENTS <components...>] ...)`
- `link_boost_to_target(<target> [COMPONENTS <components...>] [INTERFACE_TARGET <target_name>])`

**Features:**

- Multiple integration methods (FetchContent, find_package, system packages)
- Configurable Boost version and components
- Automatic component linking
- Cross-platform support
- Flexible build options (shared/static libraries, testing)

**Usage:**

```cmake
include(cmake/3rdparty/BoostConfig)
add_boost_dependency(
    METHOD FETCH
    VERSION "1.84.0"
    COMPONENTS system filesystem thread chrono
    BUILD_SHARED_LIBS ON
)
link_boost_to_target(MyTarget COMPONENTS system filesystem)
```

#### `QtDeployment.cmake`

Qt framework deployment for Windows.

**Functions:**

- `find_windeployqt([CUSTOM_PATH <path>])`
- `deploy_qt_dependencies(<target> [QML_DIR <dir>] [RELEASE_ONLY <ON|OFF>] ...)`

**Features:**

- Qt DLL deployment
- Qt plugin deployment
- Windows-specific Qt deployment
- `windeployqt` integration

### Utilities (`utils/`)

#### `WarningSuppression.cmake`

Warning suppression configuration.

**Functions:**

- `suppress_warnings(<target> [KEEP <warning1> <warning2> ...])`

**Features:**

- Suppress all warnings or all except specified
- MSVC warning code support (numeric codes)
- GCC/Clang warning name support
- Intel ICC warning code support
- Dynamic warning code generation

#### `CompileCommandsConfig.cmake`

`compile_commands.json` generation for language servers.

**Functions:**

- `configure_compile_commands([ENABLE <ON|OFF>] [OUTPUT_DIR <dir>] ...)`

**Features:**

- Automatic `compile_commands.json` generation
- Cross-platform symlink/copy support
- Language server integration (clangd, etc.)

#### `GenerateBuildInfo.cmake`

Build information generation.

**Functions:**

- `generate_build_info_file(<target> <output_file>)` writes a report with Python 3.8+ (txt, json, yaml or ini) or a native text report with the `.txt` extension. When the target context is unchanged, both writers refresh the report on reconfiguration using the binary and configuration recorded by the last successful post-build run.
- `save_target_properties(<target> <properties_file>)` saves the target settings for a post-build report.
- `get_applied_optimization_level(<target> <config> <out_var> [LANGUAGE <C|CXX>])`: the last optimization flag (`-O2`, `/O2`, ...) of the directory's `CMAKE_<LANG>_FLAGS` and `CMAKE_<LANG>_FLAGS_<CONFIG>`, the target's compile options and the interface options of the targets it links, taken in the order CMake builds the command line (depth first, repeated options once). A trailing `?` (`-O3?`) says that something that could not be evaluated may carry a later one: a generator expression such as `$<TARGET_PROPERTY>` that names a flag, a link item of that kind, an unclosed expression or a namespaced import visible only in a subdirectory. The language is the target's: CXX when it has C++ sources, else C
- `get_applied_optimization_levels(<target> <out_var> [<config>...])`: the same for every configuration, as `<config>=<flag>` items (`<config> (C)=<flag>` for the C sources of a mixed target). Each call includes changes to transitive dependencies. Duplicate options are removed before splitting `SHELL:` groups

Call these functions after the last change to the target, its dependencies and its directory's flags. Per-source flags and `COMPILE_FLAGS` are not read. If possible, query the target from a directory where its imported dependencies are visible. Starting with CMake 3.21, a hidden import can be marked with `?` even when its name contains no `::`. Earlier versions cannot distinguish a plain hidden import from a system library by name.

**Features:**

- Build timestamp generation
- Git information integration. By default a project in a subdirectory can use the enclosing checkout. If the source directory must be a checkout itself, set `GBINFO_REQUIRE_GIT_ROOT` to `ON` before calling both `save_target_properties` and `generate_build_info_file`. A repository, a linked worktree and a submodule each supply their own revision. For an archive inside another checkout, the native report shows `- (not available)` and the Python report sets `git.available` to `false`. Direct Python callers can use `build_report(context, source_dir, binary_path, require_git_root=True)`.
- Version information embedding
- Build configuration details
- `optimization.level` and `optimization.lto_enabled` record the project's requested profile and LTO setting. For instance, PORTABLE ignores an LTO request. `optimization.applied` reports the optimization flags of the target for each configuration. The POST_BUILD script accepts `-Dbuild_config=<config>` (`$<CONFIG>`) to report one configuration.

#### `GenerateBuildInfoScript.cmake`

Run with `cmake -Dtarget_name=<target> -Doutput_file=<report> -Dtarget_properties_file=<properties_file> -Dtarget_binary_path=$<TARGET_FILE:target> -Dbuild_config=$<CONFIG> -P GenerateBuildInfoScript.cmake` in a post-build command. Pass `-Dpython_executable=${GBINFO_PYTHON_EXECUTABLE}` and `-Dbuild_info_format=<format>` to use the Python writer. Without an explicit configuration the script can match a unique target path recorded by a multi-config generator. If a text fallback would leave a stale structured report in place, the script fails so it cannot be packaged as current.

#### `RecursiveSourceCollection.cmake`

Universal recursive source file collection for C/C++ projects.

**Functions:**

- `collect_sources_recursive(<dir> <result_var> [EXCLUDE_DIRS <dirs...>] [EXCLUDE_PATTERNS <patterns...>] [INCLUDE_EXAMPLES <ON|OFF>] [INCLUDE_TESTS <ON|OFF>] [EXTENSIONS <exts...>])`
- `collect_sources_recursive_multiple(<result_var> DIRS <dirs...> [EXCLUDE_DIRS <dirs...>] ...)`

**Features:**

- Recursive file discovery without hardcoding file names
- Configurable exclusion patterns (directories, file patterns)
- Optional inclusion of examples and tests
- Support for multiple file extensions (cpp, hpp, c, h, etc.)
- Flexible filtering options

**Usage:**

```cmake
include(cmake/utils/RecursiveSourceCollection)

# Collect sources from a single directory
collect_sources_recursive("${CMAKE_SOURCE_DIR}/src/api" API_SOURCES
    EXCLUDE_DIRS "3rdparty" "tests"
    INCLUDE_EXAMPLES OFF
    INCLUDE_TESTS OFF
    EXTENSIONS "cpp" "hpp"
)

# Collect sources from multiple directories
collect_sources_recursive_multiple(ALL_SOURCES
    DIRS
        "${CMAKE_SOURCE_DIR}/src/api"
        "${CMAKE_SOURCE_DIR}/src/core"
    EXCLUDE_DIRS "3rdparty" "tests" "test"
    INCLUDE_EXAMPLES ${BUILD_EXAMPLES}
    INCLUDE_TESTS OFF
    EXTENSIONS "cpp" "hpp"
)
```

#### `LibraryVersioning.cmake`

Universal library versioning and vendor metadata for shared libraries.

**Functions:**

- `apply_library_versioning(<TARGET_NAME> [LIBRARY_DESCRIPTION <desc>] [PROJECT_VERSION <version>] [VENDOR_NAME <name>] [VENDOR_EMAIL <email>] [VENDOR_COMPANY <company>] [COPYRIGHT_YEAR <year>] ...)`

**Features:**

- Automatic version embedding in shared libraries (.dll, .so)
- Windows version resource file generation
- Linux library versioning (SOVERSION, VERSION)
- Vendor metadata embedding (company, author, contact)
- Copyright information
- Cross-platform support

**Usage:**

```cmake
include(cmake/utils/LibraryVersioning)

apply_library_versioning(
    TARGET_NAME MyLibrary
    LIBRARY_DESCRIPTION "My Awesome Library"
    PROJECT_VERSION "1.2.3"
    VENDOR_NAME "John Doe"
    VENDOR_EMAIL "john@example.com"
    VENDOR_COMPANY "My Company Ltd."
    COPYRIGHT_YEAR "2025"
)
```

## Usage Example

```cmake
cmake_minimum_required(VERSION 3.16)
set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} "${CMAKE_SOURCE_DIR}/cmake")

# Windows + Ninja from a normal terminal: import vcvars before project()
include(core/MsvcVcvarsConfig)
configure_msvc_vcvars()

project(MyProject VERSION 1.0.0)

# Core configuration
include(core/CompilerFlags)
include(core/LinkerFlags)
include(core/VersionConfig)

# Configure compiler flags
configure_compiler_flags(MyApp STANDARD 20 WARNINGS HIGH)

# Configure linker with LTO
configure_linker_flags(MyApp LTO ON)

# Hardware optimizations
include(optimizations/HardwareOptimization)
configure_hardware_optimization(MyApp OPTIMIZATIONS AVX2 FAST_MATH)

# Testing
include(testing/TestingConfig)
configure_testing(FRAMEWORK GOOGLETEST)
add_test_executable(MyTests SOURCES test_main.cpp)

# Static analysis
include(analysis/StaticAnalysisConfig)
configure_static_analysis(MyApp CLANG_TIDY ON)

# Installation
include(deployment/InstallConfig)
configure_install_rules(MyApp INCLUDE_DIRS include/)

# Compile commands for language servers
include(utils/CompileCommandsConfig)
configure_compile_commands(ENABLE ON)
```

## Requirements

- **CMake**: 3.16 or higher
- **Compilers**: MSVC 2019+, GCC 7+, Clang 10+, or Intel ICC 19+
- **Platforms**: Windows (10+), Linux, macOS (10.14+)

## License

--freeware--

## Contributing

Contributions are welcome! Please ensure that:

- All functions are cross-platform compatible
- Documentation is updated
- Code follows CMake best practices
- Tests are added for new features

## Support

For issues, questions, or contributions, please open an issue or submit a pull request.
