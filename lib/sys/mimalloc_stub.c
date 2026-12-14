// MoonRoute infrastructure, no OSRM source.

#include <moonbit.h>

extern void mi_option_enable(int option);

enum { MI_OPTION_ALLOW_LARGE_OS_PAGES = 6 };

MOONBIT_FFI_EXPORT
void moonroute_mimalloc_enable_large_os_pages(void) {
  mi_option_enable(MI_OPTION_ALLOW_LARGE_OS_PAGES);
}
