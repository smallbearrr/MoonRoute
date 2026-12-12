#include <moonbit.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

MOONBIT_FFI_EXPORT
int32_t moonroute_mlockall_current_future(void) {
#ifdef __linux__
  return mlockall(MCL_CURRENT | MCL_FUTURE) < 0 ? -errno : 0;
#else
  return -ENOSYS;
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_open(moonbit_bytes_t name, int32_t mode) {
  int flags = mode == 0 ? O_RDONLY : O_RDWR;
  if (mode == 2) flags |= O_CREAT;
  int descriptor = shm_open((const char *)name, flags, 0644);
  return descriptor < 0 ? -errno : descriptor;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_lock_file(int32_t descriptor) {
  return flock(descriptor, LOCK_EX) < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_resize(int32_t descriptor, int64_t size) {
  return ftruncate(descriptor, (off_t)size) < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
int64_t moonroute_shm_map(int32_t descriptor, int64_t size) {
  void *address = mmap(NULL, (size_t)size, PROT_READ | PROT_WRITE, MAP_SHARED,
                       descriptor, 0);
  return address == MAP_FAILED ? 0 : (int64_t)(intptr_t)address;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_unmap(int64_t address, int64_t size) {
  return munmap((void *)(intptr_t)address, (size_t)size);
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_unlink(moonbit_bytes_t name) { return shm_unlink((const char *)name); }

struct monitor_sync {
  pthread_mutex_t mutex;
  pthread_cond_t condition;
};

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_cond_offset(void) {
  return (int32_t)offsetof(struct monitor_sync, condition);
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_sync_size(void) { return (int32_t)sizeof(struct monitor_sync); }

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_mutex_init(int64_t address) {
  pthread_mutexattr_t attributes;
  int result = pthread_mutexattr_init(&attributes);
  if (result == 0) {
    result = pthread_mutexattr_setpshared(&attributes, PTHREAD_PROCESS_SHARED);
    if (result == 0)
      result = pthread_mutex_init((pthread_mutex_t *)(intptr_t)address, &attributes);
    pthread_mutexattr_destroy(&attributes);
  }
  return result == 0 ? 0 : -result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_cond_init(int64_t address) {
  pthread_condattr_t attributes;
  int result = pthread_condattr_init(&attributes);
  if (result == 0) {
    result = pthread_condattr_setpshared(&attributes, PTHREAD_PROCESS_SHARED);
    if (result == 0)
      result = pthread_cond_init((pthread_cond_t *)(intptr_t)address, &attributes);
    pthread_condattr_destroy(&attributes);
  }
  return result == 0 ? 0 : -result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_mutex_lock(int64_t address) {
  int result = pthread_mutex_lock((pthread_mutex_t *)(intptr_t)address);
  return result == 0 ? 0 : -result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_mutex_trylock(int64_t address) {
  int result = pthread_mutex_trylock((pthread_mutex_t *)(intptr_t)address);
  if (result == EBUSY) return 0;
  return result == 0 ? 1 : -result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_mutex_unlock(int64_t address) {
  int result = pthread_mutex_unlock((pthread_mutex_t *)(intptr_t)address);
  return result == 0 ? 0 : -result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_cond_wait(int64_t condition, int64_t mutex) {
  int result = pthread_cond_wait((pthread_cond_t *)(intptr_t)condition,
                                 (pthread_mutex_t *)(intptr_t)mutex);
  return result == 0 ? 0 : -result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_cond_broadcast(int64_t condition) {
  int result = pthread_cond_broadcast((pthread_cond_t *)(intptr_t)condition);
  return result == 0 ? 0 : -result;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_process_id(void) { return (int32_t)getpid(); }

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_read(int64_t address, int32_t offset, moonbit_bytes_t bytes,
                           int32_t size) {
  memcpy(bytes, (const char *)(intptr_t)address + offset, (size_t)size);
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_shm_write(int64_t address, int32_t offset, moonbit_bytes_t bytes,
                            int32_t size) {
  memcpy((char *)(intptr_t)address + offset, bytes, (size_t)size);
  return 0;
}
