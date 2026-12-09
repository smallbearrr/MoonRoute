// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/meminfo.hpp
#include <moonbit.h>
#include <stdint.h>

#ifndef _WIN32
#include <sys/resource.h>
#endif

MOONBIT_FFI_EXPORT
uint64_t moonroute_peak_resident_memory_bytes(void) {
#ifdef _WIN32
  return UINT64_MAX;
#else
  struct rusage usage;
  if (getrusage(RUSAGE_SELF, &usage) != 0) {
    return 0;
  }
#ifdef __linux__
  return (uint64_t)usage.ru_maxrss * 1024;
#else
  return (uint64_t)usage.ru_maxrss;
#endif
#endif
}
