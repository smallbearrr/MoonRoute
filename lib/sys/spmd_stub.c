// MoonRoute infrastructure, no OSRM source.

#define _GNU_SOURCE
#include <moonbit.h>
#include <errno.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <sys/resource.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#ifdef __linux__
#include <linux/futex.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#endif

struct spmd_barrier {
  int32_t participants;
  pid_t parent;
  _Atomic int32_t arrived;
  _Atomic uint32_t generation;
  _Atomic int32_t aborted;
  _Atomic int32_t finished;
  pid_t children[];
};

static int64_t usage_microseconds(struct rusage usage) {
  return (int64_t)usage.ru_utime.tv_sec * 1000000 +
         (int64_t)usage.ru_utime.tv_usec +
         (int64_t)usage.ru_stime.tv_sec * 1000000 +
         (int64_t)usage.ru_stime.tv_usec;
}

MOONBIT_FFI_EXPORT
int64_t moonroute_spmd_cpu_time_microseconds(void) {
  struct rusage self_usage;
  struct rusage child_usage;
  if (getrusage(RUSAGE_SELF, &self_usage) != 0 ||
      getrusage(RUSAGE_CHILDREN, &child_usage) != 0)
    return -1;
  return usage_microseconds(self_usage) + usage_microseconds(child_usage);
}

static size_t barrier_size(int32_t participants) {
  return sizeof(struct spmd_barrier) + (size_t)(participants - 1) * sizeof(pid_t);
}

static void wake_group(struct spmd_barrier *barrier) {
#ifdef __linux__
  syscall(SYS_futex, &barrier->generation, FUTEX_WAKE, INT32_MAX, NULL, NULL, 0);
#else
  (void)barrier;
#endif
}

static void abort_group(struct spmd_barrier *barrier) {
  atomic_store_explicit(&barrier->aborted, 1, memory_order_release);
  wake_group(barrier);
}

MOONBIT_FFI_EXPORT
int64_t moonroute_spmd_init(int32_t participants) {
  struct spmd_barrier *barrier = mmap(
      NULL, barrier_size(participants), PROT_READ | PROT_WRITE,
      MAP_SHARED | MAP_ANONYMOUS, -1, 0);
  if (barrier == MAP_FAILED) return 0;
  barrier->participants = participants;
  barrier->parent = getpid();
  atomic_init(&barrier->arrived, 0);
  atomic_init(&barrier->generation, 0);
  atomic_init(&barrier->aborted, 0);
  atomic_init(&barrier->finished, 0);
  return (int64_t)(intptr_t)barrier;
}

MOONBIT_FFI_EXPORT
void moonroute_spmd_register_worker(int64_t address, int32_t worker, int32_t pid) {
  struct spmd_barrier *barrier = (void *)(intptr_t)address;
  barrier->children[worker - 1] = (pid_t)pid;
}

// Only the parent can observe child exit status. Leave each PID unreaped
// until cleanup so it cannot be reused before cancellation and waitpid.
static int child_exited(struct spmd_barrier *barrier) {
  for (int32_t worker = 0; worker < barrier->participants - 1; ++worker) {
    siginfo_t info = {0};
    if (waitid(P_PID, barrier->children[worker], &info,
               WEXITED | WNOHANG | WNOWAIT) < 0) {
      if (errno != EINTR) return 1;
    } else if (info.si_pid != 0) {
      return 1;
    }
  }
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_wait(int64_t address) {
  struct spmd_barrier *barrier = (void *)(intptr_t)address;
  if (atomic_load_explicit(&barrier->aborted, memory_order_acquire)) return 0;
  uint32_t generation =
      atomic_load_explicit(&barrier->generation, memory_order_acquire);
  if (atomic_load_explicit(&barrier->finished, memory_order_acquire)) {
    abort_group(barrier);
    return 0;
  }
  int32_t arrived =
      atomic_fetch_add_explicit(&barrier->arrived, 1, memory_order_acq_rel);
  if (arrived + 1 == barrier->participants) {
    atomic_store_explicit(&barrier->arrived, 0, memory_order_relaxed);
    atomic_store_explicit(&barrier->generation, generation + 1,
                          memory_order_release);
    wake_group(barrier);
    return !atomic_load_explicit(&barrier->aborted, memory_order_acquire);
  }

  int parent = getpid() == barrier->parent;
  for (;;) {
    if (atomic_load_explicit(&barrier->aborted, memory_order_acquire)) return 0;
    if (atomic_load_explicit(&barrier->generation, memory_order_acquire) !=
        generation)
      return 1;
#ifdef __linux__
    struct timespec poll_interval = {.tv_nsec = 10000000};
    long result = syscall(SYS_futex, &barrier->generation, FUTEX_WAIT,
                          generation, &poll_interval, NULL, 0);
    if (result == 0 || errno == EAGAIN || errno == EINTR) continue;
    if (errno != ETIMEDOUT) {
      abort_group(barrier);
      return 0;
    }
#else
    struct timespec poll_interval = {.tv_nsec = 100000};
    nanosleep(&poll_interval, NULL);
#endif
    if ((atomic_load_explicit(&barrier->finished, memory_order_acquire) ||
         (parent ? child_exited(barrier) : getppid() != barrier->parent)) &&
        atomic_load_explicit(&barrier->generation, memory_order_acquire) ==
            generation) {
      abort_group(barrier);
      return 0;
    }
  }
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_aborted(int64_t address) {
  struct spmd_barrier *barrier = (void *)(intptr_t)address;
  return atomic_load_explicit(&barrier->aborted, memory_order_acquire);
}

MOONBIT_FFI_EXPORT
void moonroute_spmd_abort(int64_t address) {
  abort_group((void *)(intptr_t)address);
}

MOONBIT_FFI_EXPORT
void moonroute_spmd_kill_worker(int32_t pid) {
  kill((pid_t)pid, SIGKILL);
}

MOONBIT_FFI_EXPORT
void moonroute_spmd_free(int64_t address) {
  struct spmd_barrier *barrier = (void *)(intptr_t)address;
  munmap(barrier, barrier_size(barrier->participants));
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_group_signal_state_ok(void) {
  struct sigaction action;
  return sigaction(SIGCHLD, NULL, &action) == 0 &&
         action.sa_handler == SIG_DFL && !(action.sa_flags & SA_NOCLDWAIT);
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_groups_begin(void) {
#ifdef __linux__
  int previous;
  if (!moonroute_spmd_group_signal_state_ok() ||
      prctl(PR_GET_CHILD_SUBREAPER, &previous, 0L, 0L, 0L) < 0 ||
      (!previous && prctl(PR_SET_CHILD_SUBREAPER, 1L, 0L, 0L, 0L) < 0))
    return -1;
  return previous;
#else
  return -1;
#endif
}

MOONBIT_FFI_EXPORT
void moonroute_spmd_groups_end(int32_t previous) {
#ifdef __linux__
  if (!previous) prctl(PR_SET_CHILD_SUBREAPER, 0L, 0L, 0L, 0L);
#else
  (void)previous;
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_group_child_enter(int32_t parent) {
#ifdef __linux__
  // Close the race between fork and setting the parent-death signal.
  return prctl(PR_SET_PDEATHSIG, SIGKILL, 0L, 0L, 0L) == 0 && getppid() == parent;
#else
  (void)parent;
  return 0;
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_group_owner_enter(int32_t parent) {
  return moonroute_spmd_group_child_enter(parent) && setpgid(0, 0) == 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_group_reap_orphans(int32_t group) {
  // When an owner has been waited on, any remaining children have already
  // been adopted here. Their inherited process group identifies the batch.
  int success = 1;
  for (;;) {
    pid_t pid = waitpid(-(pid_t)group, NULL, 0);
    if (pid < 0 && errno == EINTR) continue;
    if (pid < 0) return success && errno == ECHILD;
    success = 0;
  }
}

MOONBIT_FFI_EXPORT
void moonroute_spmd_group_participant_finished(int64_t address) {
  struct spmd_barrier *barrier = (void *)(intptr_t)address;
  atomic_store_explicit(&barrier->finished, 1, memory_order_release);
  wake_group(barrier);
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_test_gone(int32_t pid) {
  return pid > 0 && kill((pid_t)pid, 0) < 0 && errno == ESRCH;
}

static void test_sigchld_handler(int signum) { (void)signum; }

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_test_sigchld(int32_t mode) {
  static struct sigaction previous;
  if (!mode) return sigaction(SIGCHLD, &previous, NULL) == 0;
  struct sigaction action = {0};
  sigemptyset(&action.sa_mask);
  action.sa_handler = mode == 1 ? SIG_IGN :
                      (mode == 3 ? test_sigchld_handler : SIG_DFL);
  if (mode == 2) action.sa_flags = SA_NOCLDWAIT;
  return sigaction(SIGCHLD, &action, &previous) == 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_spmd_group_reap_round(int64_t address) {
  struct spmd_barrier *barrier = (void *)(intptr_t)address;
  // Observe all exit statuses without blocking on a worker that is waiting
  // at a barrier after a peer has failed.
  for (;;) {
    int remaining = 0;
    for (int32_t i = 0; i < barrier->participants - 1; ++i) {
      pid_t pid = barrier->children[i];
      if (pid == 0) continue;
      int status;
      pid_t result;
      do {
        result = waitpid(pid, &status, WNOHANG);
      } while (result < 0 && errno == EINTR);
      if (result == 0) {
        if (atomic_load_explicit(&barrier->aborted, memory_order_acquire))
          kill(pid, SIGKILL);
        ++remaining;
      } else {
        barrier->children[i] = 0;
        if (result != pid || !WIFEXITED(status) || WEXITSTATUS(status) != 0)
          abort_group(barrier);
      }
    }
    if (!remaining)
      return !atomic_load_explicit(&barrier->aborted, memory_order_acquire);
    const struct timespec interval = {.tv_nsec = 100000};
    nanosleep(&interval, NULL);
  }
}
