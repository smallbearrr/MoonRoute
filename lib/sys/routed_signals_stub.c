// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/routed.cpp
#ifndef _WIN32
#define _POSIX_C_SOURCE 200809L
#endif
#include <moonbit.h>
#include <signal.h>

#ifdef _WIN32
#include <windows.h>

static volatile LONG termination_signal;
static int handlers_installed;

static BOOL WINAPI on_console_control(DWORD event) {
  switch (event) {
  case CTRL_C_EVENT:
    InterlockedExchange(&termination_signal, SIGINT);
    return TRUE;
  case CTRL_BREAK_EVENT:
    InterlockedExchange(&termination_signal, SIGBREAK);
    return TRUE;
  case CTRL_CLOSE_EVENT:
  case CTRL_SHUTDOWN_EVENT:
    InterlockedExchange(&termination_signal, SIGTERM);
    return TRUE;
  default:
    return FALSE;
  }
}

MOONBIT_FFI_EXPORT
int32_t moonroute_signal_ready_pid(int32_t pid) {
  (void)pid;
  return 0;
}

MOONBIT_FFI_EXPORT
void moonroute_notify_parent_ready(void) {}

MOONBIT_FFI_EXPORT
int32_t moonroute_install_termination_handlers(void) {
  if (handlers_installed) {
    return 0;
  }
  InterlockedExchange(&termination_signal, 0);
  handlers_installed = SetConsoleCtrlHandler(on_console_control, TRUE);
  return handlers_installed;
}

MOONBIT_FFI_EXPORT
void moonroute_restore_termination_handlers(void) {
  SetConsoleCtrlHandler(on_console_control, FALSE);
  handlers_installed = 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_pending_termination_signal(void) {
  return InterlockedCompareExchange(&termination_signal, 0, 0);
}

#else
#include <pthread.h>
#include <unistd.h>

static const int termination_signals[] = {SIGINT, SIGQUIT, SIGTERM};
static struct sigaction previous_handlers[3];
static int installed_count;
static volatile sig_atomic_t termination_signal;
static sigset_t previous_mask;
static int previous_mask_saved;

static void record_termination_signal(int signal) {
  termination_signal = signal;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_signal_ready_pid(int32_t pid) {
  return pid > 0 && kill((pid_t)pid, SIGUSR1) == 0;
}

MOONBIT_FFI_EXPORT
void moonroute_notify_parent_ready(void) {
  (void)moonroute_signal_ready_pid(getppid());
}

MOONBIT_FFI_EXPORT
void moonroute_restore_termination_handlers(void) {
  while (installed_count > 0) {
    int i = --installed_count;
    sigaction(termination_signals[i], &previous_handlers[i], NULL);
  }
  if (previous_mask_saved) {
    pthread_sigmask(SIG_SETMASK, &previous_mask, NULL);
    previous_mask_saved = 0;
  }
}

MOONBIT_FFI_EXPORT
int32_t moonroute_install_termination_handlers(void) {
  if (installed_count != 0) {
    return 0;
  }
  termination_signal = 0;
  if (pthread_sigmask(SIG_SETMASK, NULL, &previous_mask) != 0) {
    return 0;
  }
  previous_mask_saved = 1;
  struct sigaction action = {0};
  action.sa_handler = record_termination_signal;
  action.sa_flags = SA_RESTART;
  sigemptyset(&action.sa_mask);
  for (int i = 0; i < 3; ++i) {
    if (sigaction(termination_signals[i], &action, &previous_handlers[i]) != 0) {
      moonroute_restore_termination_handlers();
      return 0;
    }
    ++installed_count;
  }
  sigset_t unblocked;
  sigemptyset(&unblocked);
  for (int i = 0; i < 3; ++i) {
    sigaddset(&unblocked, termination_signals[i]);
  }
  if (pthread_sigmask(SIG_UNBLOCK, &unblocked, NULL) != 0) {
    moonroute_restore_termination_handlers();
    return 0;
  }
  return 1;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_pending_termination_signal(void) {
  return termination_signal;
}
#endif
