// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/fingerprint.hpp, src/util/fingerprint.cpp

#include <moonbit.h>
#include <stdint.h>

MOONBIT_FFI_EXPORT
int32_t moonroute_operating_system(void) {
#if defined(_WIN32)
  return 2;
#elif defined(__APPLE__)
  return 3;
#elif defined(__linux__)
  return 1;
#elif defined(__FreeBSD__)
  return 4;
#else
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_byte_order(void) {
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && \
    __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
  return 1;
#elif defined(__BYTE_ORDER__) && defined(__ORDER_BIG_ENDIAN__) && \
      __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
  return 2;
#else
  const uint32_t value = UINT32_C(0x01020304);
  const unsigned char *bytes = (const unsigned char *)&value;
  if (bytes[0] == 4 && bytes[1] == 3 && bytes[2] == 2 && bytes[3] == 1) {
    return 1;
  }
  if (bytes[0] == 1 && bytes[1] == 2 && bytes[2] == 3 && bytes[3] == 4) {
    return 2;
  }
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_pointer_bytes(void) {
  return (int32_t)sizeof(void *);
}
