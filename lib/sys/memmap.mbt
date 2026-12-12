// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/mmap_memory_allocator.cpp, src/engine/datafacade/process_memory_allocator.cpp

///|
/// Maps a file read-only and returns its base address and byte length.
/// An empty file returns `(0L, 0L)`. Release the pair with `munmap_file`.
pub fn mmap_file_readonly(path : String) -> (Int64, Int64) raise {
  mmap_file_readonly_impl(path)
}

///|
/// Releases a mapping returned by `mmap_file_readonly`. Zero length is a no-op
/// on native.
pub fn munmap_file(address : Int64, length : Int64) -> Unit raise {
  munmap_file_impl(address, length)
}

///|
/// Allocates zeroed process-local memory. Even a zero-byte request returns an
/// address that the caller must release with `mem_free`.
pub fn mem_alloc_zeroed(size : Int64) -> Int64 raise {
  mem_alloc_zeroed_impl(size)
}
