// MoonRoute infrastructure, no OSRM source.

#define _DEFAULT_SOURCE
#include <moonbit.h>

#ifdef __linux__
#include <errno.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdio.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/wait.h>
#include <unistd.h>

struct routing_startup {
  _Atomic int32_t port;
  _Atomic int32_t ready_count;
};
#endif

MOONBIT_FFI_EXPORT
int32_t moonroute_fork_routing_worker(void) {
#ifdef __linux__
  if (fflush(NULL) == EOF) return -1;
  pid_t parent = getpid();
  pid_t pid = fork();
  if (pid == 0) {
    // Cover the race where the parent dies before prctl is installed.
    if (prctl(PR_SET_PDEATHSIG, SIGKILL, 0L, 0L, 0L) < 0 ||
        getppid() != parent) {
      _exit(1);
    }
  }
  return (int32_t)pid;
#else
  return -1;
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_signal_routing_worker(int32_t pid, int32_t signal, int32_t force) {
#ifdef __linux__
  if (pid > 0 && (signal > 0 || force)) {
    return kill((pid_t)pid, force ? SIGKILL : signal) == 0 || errno == ESRCH;
  }
#endif
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_wait_routing_worker(int32_t pid, int32_t block) {
#ifdef __linux__
  if (pid <= 0) return INT32_MIN;
  int status;
  pid_t result;
  do {
    result = waitpid((pid_t)pid, &status, block ? 0 : WNOHANG);
  } while (result < 0 && errno == EINTR);
  if (result == 0) return INT32_MAX;
  if (result < 0) return INT32_MIN;
  if (WIFEXITED(status)) return WEXITSTATUS(status);
  if (WIFSIGNALED(status)) return -WTERMSIG(status);
#endif
  return INT32_MIN;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_routing_worker_term_signal(void) {
#ifdef __linux__
  return SIGTERM;
#else
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int64_t moonroute_routing_startup_map(void) {
#ifdef __linux__
  struct routing_startup *startup =
      mmap(NULL, sizeof(*startup), PROT_READ | PROT_WRITE,
           MAP_SHARED | MAP_ANONYMOUS, -1, 0);
  if (startup != MAP_FAILED) {
    atomic_init(&startup->port, 0);
    atomic_init(&startup->ready_count, 0);
    return (int64_t)(intptr_t)startup;
  }
#endif
  return 0;
}

MOONBIT_FFI_EXPORT
void moonroute_routing_startup_unmap(int64_t address) {
#ifdef __linux__
  munmap((void *)(intptr_t)address, sizeof(struct routing_startup));
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_routing_startup_read(int64_t address, int32_t count) {
#ifdef __linux__
  struct routing_startup *startup = (void *)(intptr_t)address;
  return atomic_load(count ? &startup->ready_count : &startup->port);
#else
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
void moonroute_routing_startup_publish(int64_t address, int32_t port) {
#ifdef __linux__
  struct routing_startup *startup = (void *)(intptr_t)address;
  if (port > 0) {
    atomic_store(&startup->port, port);
  } else {
    atomic_fetch_add(&startup->ready_count, 1);
  }
#endif
}
