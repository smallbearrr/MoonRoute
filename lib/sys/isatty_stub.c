// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/isatty.hpp
#include <moonbit.h>
#include <stdio.h>

#if defined(__unix__) || (defined(__APPLE__) && defined(__MACH__))
#include <unistd.h>
#elif defined(_WIN32) || defined(WIN32)
#include <io.h>
#define isatty _isatty
#define fileno _fileno
#else
#error Unknown platform - isatty implementation required
#endif

MOONBIT_FFI_EXPORT
int32_t moonroute_stdout_isatty(void) {
  return isatty(fileno(stdout)) != 0;
}
