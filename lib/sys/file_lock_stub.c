// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/storage/storage.cpp

#include <moonbit.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <unistd.h>

MOONBIT_FFI_EXPORT
int32_t moonroute_file_lock_open(moonbit_bytes_t path) {
  int descriptor = open((const char *)path, O_RDWR | O_CLOEXEC);
  return descriptor < 0 ? -errno : descriptor;
}

static int32_t change_file_lock(int32_t descriptor, int command, short type) {
  struct flock lock = {0};
  lock.l_type = type;
  lock.l_whence = SEEK_SET;
  int status;
  do {
    status = fcntl(descriptor, command, &lock);
  } while (status < 0 && errno == EINTR);
  return status < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_file_lock_try(int32_t descriptor) {
  int32_t status = change_file_lock(descriptor, F_SETLK, F_WRLCK);
  if (status == -EACCES || status == -EAGAIN) return 0;
  return status == 0 ? 1 : status;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_file_lock_wait(int32_t descriptor) {
  return change_file_lock(descriptor, F_SETLKW, F_WRLCK);
}

MOONBIT_FFI_EXPORT
int32_t moonroute_file_lock_unlock(int32_t descriptor) {
  return change_file_lock(descriptor, F_SETLK, F_UNLCK);
}
