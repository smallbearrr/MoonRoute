#include <moonbit.h>
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

MOONBIT_FFI_EXPORT
int32_t moonroute_fs_mkdir(moonbit_bytes_t path) {
  return mkdir((const char *)path, 0700) < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fs_directory(moonbit_bytes_t path) {
  struct stat info;
  if (stat((const char *)path, &info) < 0) return -errno;
  return S_ISDIR(info.st_mode) ? 1 : 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fs_path_status(moonbit_bytes_t path) {
  struct stat info;
  if (stat((const char *)path, &info) == 0) return 0;
  return errno == ENOENT || errno == ENOTDIR ? -2 : -errno;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t moonroute_fs_realpath(moonbit_bytes_t path,
                                      int32_t *error_number) {
  char *resolved = realpath((const char *)path, NULL);
  *error_number = resolved == NULL ? errno : 0;
  const char *text = resolved == NULL ? strerror(*error_number) : resolved;
  size_t length = strlen(text);
  moonbit_bytes_t result = moonbit_make_bytes(length, 0);
  memcpy(result, text, length);
  free(resolved);
  return result;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t moonroute_fs_getcwd(int32_t *error_number) {
  char *directory = getcwd(NULL, 0);
  if (directory == NULL) {
    *error_number = errno;
    return moonbit_make_bytes(0, 0);
  }
  *error_number = 0;
  size_t length = strlen(directory);
  moonbit_bytes_t result = moonbit_make_bytes(length, 0);
  memcpy(result, directory, length);
  free(directory);
  return result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fs_rmdir(moonbit_bytes_t path) {
  return rmdir((const char *)path) < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
uint32_t moonroute_fs_getuid(void) { return (uint32_t)getuid(); }

MOONBIT_FFI_EXPORT
int32_t moonroute_fs_getenv(moonbit_bytes_t name, moonbit_bytes_t result) {
  const char *value = getenv((const char *)name);
  if (value == NULL) return -1;
  size_t length = strlen(value);
  if (length > 4095) length = 4095;
  memcpy(result, value, length);
  return (int32_t)length;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fs_setenv(moonbit_bytes_t name, moonbit_bytes_t value,
                            int32_t unset) {
  int status = unset ? unsetenv((const char *)name)
                     : setenv((const char *)name, (const char *)value, 1);
  return status < 0 ? -errno : 0;
}
