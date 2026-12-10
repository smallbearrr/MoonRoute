// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/io.hpp, src/storage/io_config.cpp
#include <moonbit.h>
#include <errno.h>
#include <stdint.h>
#include <sys/stat.h>

#if defined(_WIN32) || defined(WIN32)
#include <io.h>
#define stat _stat64
#define fstat _fstat64
#else
#include <unistd.h>
#endif

MOONBIT_FFI_EXPORT
int32_t moonroute_stat_path(moonbit_bytes_t path, int64_t *result) {
  struct stat info;
  if (stat((const char *)path, &info) != 0) {
    result[1] = errno == ENOENT || errno == ENOTDIR ? -1 : 0;
    return -errno;
  }
  result[0] = (int64_t)info.st_size;
  result[1] = (info.st_mode & S_IFMT) == S_IFREG;
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fstat_descriptor(int32_t descriptor, int64_t *result) {
  struct stat info;
  if (fstat(descriptor, &info) != 0) return -errno;
  result[0] = (int64_t)info.st_size;
  result[1] = (info.st_mode & S_IFMT) == S_IFREG;
  return 0;
}
