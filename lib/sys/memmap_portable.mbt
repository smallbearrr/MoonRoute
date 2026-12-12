// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/mmap_memory_allocator.cpp, src/engine/datafacade/process_memory_allocator.cpp

///|
fn mmap_file_readonly_impl(_path : String) -> (Int64, Int64) raise {
  raise @base.exception("File mapping is unsupported on this backend")
}

///|
fn munmap_file_impl(_address : Int64, _length : Int64) -> Unit raise {
  raise @base.exception("File unmapping is unsupported on this backend")
}

///|
fn mem_alloc_zeroed_impl(_size : Int64) -> Int64 raise {
  raise @base.exception(
    "Native memory allocation is unsupported on this backend",
  )
}

///|
/// Reports that releasing native memory is unavailable on this backend.
pub fn mem_free(_address : Int64) -> Unit raise {
  raise @base.exception("Native memory release is unsupported on this backend")
}
