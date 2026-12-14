// MoonRoute infrastructure, no OSRM source.

#define _DEFAULT_SOURCE
#include <moonbit.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

static int in_fork_join_child;

enum { CLEAR_BLOCK_SIZE = 4096 };

struct fork_join_mapping {
  size_t block_count;
  _Atomic unsigned char dirty[];
};

static size_t block_count(size_t size) {
  return (size + CLEAR_BLOCK_SIZE - 1) / CLEAR_BLOCK_SIZE;
}

static size_t mapping_size(size_t size) {
  return sizeof(struct fork_join_mapping) +
         block_count(size) * sizeof(_Atomic unsigned char) + size;
}

static unsigned char *mapping_data(struct fork_join_mapping *mapping) {
  return (unsigned char *)(mapping + 1) +
         mapping->block_count * sizeof(mapping->dirty[0]);
}

static const unsigned char *buffer_at(int64_t address, int32_t offset) {
  struct fork_join_mapping *mapping = (void *)(intptr_t)address;
  return mapping_data(mapping) + offset;
}

static unsigned char *write_at(int64_t address, size_t offset, size_t width) {
  struct fork_join_mapping *mapping = (void *)(intptr_t)address;
  if (width > 0) {
    size_t last = (offset + width - 1) / CLEAR_BLOCK_SIZE;
    for (size_t block = offset / CLEAR_BLOCK_SIZE; block <= last; ++block) {
      // Mark before writing so even a worker killed mid-write is covered.
      atomic_store_explicit(&mapping->dirty[block], 1, memory_order_relaxed);
    }
    atomic_signal_fence(memory_order_acq_rel);
  }
  return mapping_data(mapping) + offset;
}

MOONBIT_FFI_EXPORT
int64_t moonroute_fj_alloc(int32_t size) {
  if (size == 0) return 0;
  struct fork_join_mapping *mapping =
      mmap(NULL, mapping_size((size_t)size), PROT_READ | PROT_WRITE,
           MAP_SHARED | MAP_ANONYMOUS, -1, 0);
  if (mapping == MAP_FAILED) return 0;
  mapping->block_count = block_count((size_t)size);
  return (int64_t)(intptr_t)mapping;
}

MOONBIT_FFI_EXPORT
void moonroute_fj_free(int64_t address, int32_t size) {
  if (size > 0) munmap((void *)(intptr_t)address, mapping_size((size_t)size));
}

MOONBIT_FFI_EXPORT
void moonroute_fj_zero(int64_t address, int32_t size) {
  if (size == 0) return;
  struct fork_join_mapping *mapping = (void *)(intptr_t)address;
  unsigned char *data = mapping_data(mapping);
  for (size_t block = 0; block < mapping->block_count; ++block) {
    if (atomic_load_explicit(&mapping->dirty[block], memory_order_relaxed)) {
      size_t offset = block * CLEAR_BLOCK_SIZE;
      size_t remaining = (size_t)size - offset;
      memset(data + offset, 0,
             remaining < CLEAR_BLOCK_SIZE ? remaining : CLEAR_BLOCK_SIZE);
      atomic_store_explicit(&mapping->dirty[block], 0, memory_order_relaxed);
    }
  }
}

MOONBIT_FFI_EXPORT
void moonroute_fj_write_word(int64_t address, int32_t offset, int32_t width,
                            uint64_t value) {
  unsigned char *bytes = write_at(address, offset, width);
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
  size_t width = (size_t)Moonbit_array_length(bytes);
  memcpy(write_at(address, offset, width), bytes, width);
}

MOONBIT_FFI_EXPORT
void moonroute_fj_read_bytes(int64_t address, int32_t offset, moonbit_bytes_t bytes) {
  memcpy(bytes, buffer_at(address, offset), (size_t)Moonbit_array_length(bytes));
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fj_can_fork(void) {
  struct sigaction action;
  return !in_fork_join_child && sigaction(SIGCHLD, NULL, &action) == 0 &&
         action.sa_handler != SIG_IGN && !(action.sa_flags & SA_NOCLDWAIT) &&
         fflush(NULL) != EOF;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_fj_fork(void) {
  // Branch workers inherit the signal state already prepared by their root.
  if (in_fork_join_child) return (int32_t)fork();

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
int32_t moonroute_fj_open_pipe(int32_t *ends) {
  int fds[2];
  if (pipe(fds) < 0) return 0;
  if (fcntl(fds[0], F_SETFD, FD_CLOEXEC) < 0 ||
      fcntl(fds[1], F_SETFD, FD_CLOEXEC) < 0) {
    close(fds[0]);
    close(fds[1]);
    return 0;
  }
  ends[0] = fds[0];
  ends[1] = fds[1];
  return 1;
}

MOONBIT_FFI_EXPORT
void moonroute_fj_close_pipe(int32_t fd) { close(fd); }

MOONBIT_FFI_EXPORT
int32_t moonroute_fj_wait_for_pipe(int32_t reader) {
  // Workers only hold the write end. EOF also covers orphaned descendants.
  char unused;
  ssize_t result;
  do {
    result = read(reader, &unused, 1);
  } while (result < 0 && errno == EINTR);
  return result == 0;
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
