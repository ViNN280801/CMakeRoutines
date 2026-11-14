# An argument that is neither LANGUAGES nor CONFIGS is refused.
include("${MODULE_ROOT}/optimizations/OptimizationLevelConfig.cmake")
strip_default_optimization_flags(BOGUS)
