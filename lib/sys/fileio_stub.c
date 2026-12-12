#include <moonbit.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdint.h>
#include <sys/types.h>

#if defined(_WIN32) || defined(WIN32)
#include <io.h>
#include <sys/stat.h>
#define open _open
#define read _read
#define write _write
#define close _close
#define unlink _unlink
#define O_BINARY_FLAG _O_BINARY
#else
#include <unistd.h>
#define O_BINARY_FLAG 0
#endif

MOONBIT_FFI_EXPORT
void moonroute_flush_stdout(void) { fflush(stdout); }

enum {
  FILEIO_READ_ONLY = 0,
  FILEIO_WRITE_ONLY = 1,
  FILEIO_PLATFORM_OTHER = 0,
  FILEIO_PLATFORM_LINUX = 1,
  FILEIO_PLATFORM_MACOS = 2,
  FILEIO_PLATFORM_FREEBSD = 3,
  FILEIO_PLATFORM_WINDOWS = 4,
  FILEIO_CACHE_NOCACHE = 1,
  FILEIO_CACHE_RDAHEAD = 2
};

static int64_t fileio_result(int64_t result) {
  return result < 0 ? -(int64_t)errno : result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fileio_open(moonbit_bytes_t path, int32_t access,
                              int32_t create, int32_t truncate,
                              int32_t exclusive, int32_t sync) {
  int flags = O_BINARY_FLAG;
  flags |= access == FILEIO_READ_ONLY ? O_RDONLY : O_WRONLY;
  if (create) flags |= O_CREAT;
  if (truncate) flags |= O_TRUNC;
  if (exclusive) flags |= O_EXCL;
#ifdef O_SYNC
  if (sync) flags |= O_SYNC;
#endif
#ifdef _WIN32
  int result = open((const char *)path, flags, _S_IREAD | _S_IWRITE);
#else
  int result = open((const char *)path, flags, 0644);
#endif
  return result < 0 ? -errno : result;
}

MOONBIT_FFI_EXPORT
int64_t moonroute_fileio_read(int32_t descriptor, moonbit_bytes_t bytes,
                              int64_t length) {
  return fileio_result(read(descriptor, bytes, (size_t)length));
}

MOONBIT_FFI_EXPORT
int64_t moonroute_fileio_write(int32_t descriptor, moonbit_bytes_t bytes,
                               int64_t length) {
  return fileio_result(write(descriptor, bytes, (size_t)length));
}

MOONBIT_FFI_EXPORT
int64_t moonroute_fileio_seek(int32_t descriptor, int64_t offset) {
#ifdef _WIN32
  return fileio_result(_lseeki64(descriptor, offset, SEEK_SET));
#else
  return fileio_result(lseek(descriptor, (off_t)offset, SEEK_SET));
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fileio_close(int32_t descriptor) {
  int result = close(descriptor);
  return result < 0 ? -errno : result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fileio_remove(moonbit_bytes_t path) {
  int result = unlink((const char *)path);
  return result < 0 ? -errno : result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fileio_set_cache(int32_t descriptor, int32_t setting,
                                   int32_t value) {
#if defined(__APPLE__) && defined(__MACH__)
  int command = setting == FILEIO_CACHE_NOCACHE ? F_NOCACHE : F_RDAHEAD;
  int result = fcntl(descriptor, command, value);
  return result < 0 ? -errno : result;
#else
  (void)descriptor;
  (void)setting;
  (void)value;
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fileio_platform(void) {
#if defined(__linux__)
  return FILEIO_PLATFORM_LINUX;
#elif defined(__APPLE__) && defined(__MACH__)
  return FILEIO_PLATFORM_MACOS;
#elif defined(__FreeBSD__)
  return FILEIO_PLATFORM_FREEBSD;
#elif defined(_WIN32) || defined(WIN32)
  return FILEIO_PLATFORM_WINDOWS;
#else
  return FILEIO_PLATFORM_OTHER;
#endif
}
