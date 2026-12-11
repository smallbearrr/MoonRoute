// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/partition.cpp
#include <moonbit.h>
#include <stdint.h>
#include <unistd.h>

MOONBIT_FFI_EXPORT
uint32_t moonroute_hardware_concurrency(void) {
  const long count = sysconf(_SC_NPROCESSORS_ONLN);
  return count > 0 ? (uint32_t)count : 0;
}
