# Module coverage: sanitizer_profile_validate rejects an unknown profile.

include("${MODULE_ROOT}/testing/SanitizerProfile.cmake")

# The runner invokes this file directly with cmake -P and no policy setup.
# Accept a valid profile before checking the diagnostic for an invalid one.
set(_profiles ASAN_UBSAN TSAN CFI NONE)
sanitizer_profile_validate("NONE" ${_profiles})
sanitizer_profile_validate("BOGUS" ${_profiles})
