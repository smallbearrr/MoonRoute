#include <moonbit.h>
#include <errno.h>
#include <stdint.h>
#include <sys/ipc.h>
#include <sys/shm.h>
#include <time.h>

MOONBIT_FFI_EXPORT
int32_t moonroute_sysv_ftok(moonbit_bytes_t path, int32_t project_id,
                            int32_t *result) {
  key_t key = ftok((const char *)path, project_id);
  if (key == (key_t)-1) return -errno;
  result[0] = (int32_t)key;
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_sysv_shmget(int32_t key, int64_t size, int32_t create) {
  int identifier;
  if (create) {
    identifier = shmget((key_t)key, (size_t)size, 0666 | IPC_CREAT);
  } else {
    identifier = shmget((key_t)key, 1, 0666);
  }
  return identifier < 0 ? -errno : identifier;
}

MOONBIT_FFI_EXPORT
int64_t moonroute_sysv_shmat(int32_t identifier, int32_t read_only) {
  void *address = shmat(identifier, NULL, read_only ? SHM_RDONLY : 0);
  return address == (void *)-1 ? 0 : (int64_t)(intptr_t)address;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_sysv_shmdt(int64_t address) {
  return shmdt((void *)(intptr_t)address) < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_sysv_shm_stat(int32_t identifier, int64_t *result) {
  struct shmid_ds info;
  if (shmctl(identifier, IPC_STAT, &info) < 0) return -errno;
  result[0] = (int64_t)info.shm_segsz;
  result[1] = (int64_t)info.shm_nattch;
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_sysv_shm_remove(int32_t identifier) {
  return shmctl(identifier, IPC_RMID, NULL) < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_sysv_shm_lock(int32_t identifier) {
#ifdef __linux__
  return shmctl(identifier, SHM_LOCK, NULL) < 0 ? -errno : 0;
#else
  (void)identifier;
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
void moonroute_sysv_sleep_millis(int32_t milliseconds) {
  struct timespec requested = {milliseconds / 1000,
                               (long)(milliseconds % 1000) * 1000000L};
  while (nanosleep(&requested, &requested) < 0 && errno == EINTR) {}
}
