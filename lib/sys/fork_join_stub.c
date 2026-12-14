// MoonRoute infrastructure, no OSRM source.

#define _DEFAULT_SOURCE
#include <moonbit.h>
#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

static int in_fork_join_child;

static unsigned char *buffer_at(int64_t address, int32_t offset) {
  return (unsigned char *)(intptr_t)address + offset;
}

MOONBIT_FFI_EXPORT
int64_t moonroute_fj_alloc(int32_t size) {
  if (size == 0) return 0;
  void *memory = mmap(NULL, (size_t)size, PROT_READ | PROT_WRITE,
                      MAP_SHARED | MAP_ANONYMOUS, -1, 0);
  return memory == MAP_FAILED ? 0 : (int64_t)(intptr_t)memory;
}

MOONBIT_FFI_EXPORT
void moonroute_fj_free(int64_t address, int32_t size) {
  if (size > 0) munmap(buffer_at(address, 0), (size_t)size);
}

MOONBIT_FFI_EXPORT
void moonroute_fj_zero(int64_t address, int32_t size) {
  if (size > 0) memset(buffer_at(address, 0), 0, (size_t)size);
}

MOONBIT_FFI_EXPORT
void moonroute_fj_write_word(int64_t address, int32_t offset, int32_t width,
                            uint64_t value) {
  unsigned char *bytes = buffer_at(address, offset);
  for (int i = 0; i < width; ++i) bytes[i] = (unsigned char)(value >> (8 * i));
}

MOONBIT_FFI_EXPORT
uint64_t moonroute_fj_read_word(int64_t address, int32_t offset, int32_t width) {
  const unsigned char *bytes = buffer_at(address, offset);
  uint64_t value = 0;
  for (int i = 0; i < width; ++i) value |= (uint64_t)bytes[i] << (8 * i);
  return value;
}

MOONBIT_FFI_EXPORT
void moonroute_fj_write_bytes(int64_t address, int32_t offset, moonbit_bytes_t bytes) {
  memcpy(buffer_at(address, offset), bytes, (size_t)Moonbit_array_length(bytes));
}

MOONBIT_FFI_EXPORT
void moonroute_fj_read_bytes(int64_t address, int32_t offset, moonbit_bytes_t bytes) {
  memcpy(bytes, buffer_at(address, offset), (size_t)Moonbit_array_length(bytes));
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fj_can_fork(void) {
  struct sigaction action;
  return !in_fork_join_child && sigaction(SIGCHLD, NULL, &action) == 0 &&
         action.sa_handler != SIG_IGN && !(action.sa_flags & SA_NOCLDWAIT);
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fj_fork(void) {
  if (in_fork_join_child || fflush(NULL) == EOF) return -1;

  // Reset inherited handlers before letting signals run in the child.
  sigset_t blocked, previous;
  sigfillset(&blocked);
  if (sigprocmask(SIG_BLOCK, &blocked, &previous) < 0) return -1;
  pid_t pid = fork();
  if (pid == 0) {
    in_fork_join_child = 1;
    struct sigaction action = {0};
    action.sa_handler = SIG_DFL;
    sigemptyset(&action.sa_mask);
    for (int signum = 1; signum < NSIG; ++signum) {
      struct sigaction inherited;
      if (sigaction(signum, NULL, &inherited) == 0 &&
          inherited.sa_handler != SIG_DFL && inherited.sa_handler != SIG_IGN &&
          sigaction(signum, &action, NULL) < 0)
        _exit(1);
    }
  }
  if (sigprocmask(SIG_SETMASK, &previous, NULL) < 0 && pid == 0) _exit(1);
  return (int32_t)pid;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fj_wait(int32_t pid) {
  pid_t result;
  int status;
  do {
    result = waitpid((pid_t)pid, &status, 0);
  } while (result < 0 && errno == EINTR);
  return result == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0;
}

MOONBIT_FFI_EXPORT
void moonroute_fj_exit(int32_t status) {
  _exit(status);
}

MOONBIT_FFI_EXPORT
void moonroute_fj_test_signal(void) { raise(SIGKILL); }
