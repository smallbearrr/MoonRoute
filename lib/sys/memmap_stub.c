// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/mmap_memory_allocator.cpp, src/engine/datafacade/process_memory_allocator.cpp

#define _FILE_OFFSET_BITS 64
#include <moonbit.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

static int32_t map_readonly_descriptor(int descriptor, int64_t *mapping) {
  struct stat info;
  if (fstat(descriptor, &info) < 0) return -errno;
  if (!S_ISREG(info.st_mode)) return -ENODEV;
  if (info.st_size < 0 || (uintmax_t)info.st_size > INT64_MAX ||
      (uintmax_t)info.st_size > SIZE_MAX)
    return -EOVERFLOW;

  size_t length = (size_t)info.st_size;
  if (length == 0) {
    mapping[0] = 0;
    mapping[1] = 0;
    return 0;
  }

  void *address = mmap(NULL, length, PROT_READ, MAP_PRIVATE, descriptor, 0);
  if (address == MAP_FAILED) return -errno;
  mapping[0] = (int64_t)(intptr_t)address;
  mapping[1] = (int64_t)length;
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_mmap_file_readonly(moonbit_bytes_t path, int64_t *mapping) {
  int descriptor = open((const char *)path, O_RDONLY | O_CLOEXEC);
  if (descriptor < 0) return -errno;

  int32_t status = map_readonly_descriptor(descriptor, mapping);
  if (close(descriptor) < 0 && status == 0) {
    status = -errno;
    if (mapping[1] != 0)
      munmap((void *)(intptr_t)mapping[0], (size_t)mapping[1]);
  }
  return status;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_munmap_file(int64_t address, int64_t length) {
  if (length == 0) return 0;
  if (length < 0) return -EINVAL;
  if ((uint64_t)length > SIZE_MAX) return -EOVERFLOW;
  return munmap((void *)(intptr_t)address, (size_t)length) < 0 ? -errno : 0;
}

MOONBIT_FFI_EXPORT
int32_t moonroute_mem_alloc_zeroed(int64_t size, int64_t *address) {
  if (size < 0) return -EINVAL;
  if ((uint64_t)size > SIZE_MAX) return -EOVERFLOW;
  void *memory = calloc(1, size == 0 ? 1 : (size_t)size);
  if (memory == NULL) return -errno;
  *address = (int64_t)(intptr_t)memory;
  return 0;
}

MOONBIT_FFI_EXPORT
void moonroute_mem_free(int64_t address) { free((void *)(intptr_t)address); }
