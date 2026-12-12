#include <moonbit.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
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

static const int cleanup_signals[] = {
  SIGTERM, SIGSEGV, SIGINT, SIGILL, SIGABRT, SIGFPE,
};
enum { cleanup_signal_count = sizeof(cleanup_signals) / sizeof(cleanup_signals[0]) };

// Each name ends in a NUL and an extra NUL ends the list. The handler
// accesses only this process-owned copy and never invokes the runtime.
static char *cleanup_names;

static void cleanup_on_signal(int signal_number) {
  for (const char *name = cleanup_names; *name != '\0'; name += strlen(name) + 1)
    shm_unlink(name);
  _exit(128 + signal_number);
}

MOONBIT_FFI_EXPORT
int32_t moonroute_install_cleanup_signal_handlers(moonbit_bytes_t names) {
  size_t size = (size_t)Moonbit_array_length(names);
  char *copy = malloc(size + 1);
  if (copy == NULL) return -ENOMEM;
  memcpy(copy, names, size);
  copy[size] = '\0';

  struct sigaction action = {0};
  action.sa_handler = cleanup_on_signal;
  sigemptyset(&action.sa_mask);
  for (size_t i = 0; i < cleanup_signal_count; ++i)
    sigaddset(&action.sa_mask, cleanup_signals[i]);

  // Keep the handlers and their data consistent while changing them on the
  // runtime thread. The handler also masks the set while unlinking.
  sigset_t previous_mask;
  int error = pthread_sigmask(SIG_BLOCK, &action.sa_mask, &previous_mask);
  if (error != 0) {
    free(copy);
    return -error;
  }

  struct sigaction previous_actions[cleanup_signal_count];
  size_t installed = 0;
  while (installed < cleanup_signal_count &&
         sigaction(cleanup_signals[installed], &action,
                   &previous_actions[installed]) == 0)
    ++installed;

  if (installed == cleanup_signal_count) {
    free(cleanup_names);
    cleanup_names = copy;
  } else {
    error = errno;
    while (installed > 0) {
      --installed;
      sigaction(cleanup_signals[installed], &previous_actions[installed], NULL);
    }
    free(copy);
  }
  int restore_error = pthread_sigmask(SIG_SETMASK, &previous_mask, NULL);
  return error != 0 ? -error : -restore_error;
}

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
