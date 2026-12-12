// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/mmap_memory_allocator.cpp, src/engine/datafacade/process_memory_allocator.cpp

///|
#borrow(path, mapping)
extern "c" fn mmap_file_readonly_ffi(
  path : Bytes,
  mapping : FixedArray[Int64],
) -> Int32 = "moonroute_mmap_file_readonly"

///|
extern "c" fn munmap_file_ffi(address : Int64, length : Int64) -> Int32 = "moonroute_munmap_file"

///|
#borrow(address)
extern "c" fn mem_alloc_zeroed_ffi(
  size : Int64,
  address : FixedArray[Int64],
) -> Int32 = "moonroute_mem_alloc_zeroed"

///|
extern "c" fn mem_free_ffi(address : Int64) = "moonroute_mem_free"

///|
fn mmap_file_readonly_impl(path : String) -> (Int64, Int64) raise {
  let mapping = FixedArray::make(2, 0L)
  let status = mmap_file_readonly_ffi(nul_string(path), mapping)
  if status < 0 {
    raise @base.exception("File \{path} mapping failed: errno \{(-status)}")
  }
  (mapping[0], mapping[1])
}

///|
fn munmap_file_impl(address : Int64, length : Int64) -> Unit raise {
  let status = munmap_file_ffi(address, length)
  if status < 0 {
    raise @base.exception(
      "Unmapping \{length} bytes failed: errno \{(-status)}",
    )
  }
}

///|
fn mem_alloc_zeroed_impl(size : Int64) -> Int64 raise {
  let address = FixedArray::make(1, 0L)
  let status = mem_alloc_zeroed_ffi(size, address)
  if status < 0 {
    raise @base.exception("Allocating \{size} bytes failed: errno \{(-status)}")
  }
  address[0]
}

///|
/// Releases the address returned by `mem_alloc_zeroed`.
pub fn mem_free(address : Int64) -> Unit {
  mem_free_ffi(address)
}
