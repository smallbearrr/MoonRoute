// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/process_memory_allocator.hpp, src/engine/datafacade/process_memory_allocator.cpp

///|
/// Owns the contiguous process-local memory backing the index. Call `close`
/// after the index and its block addresses are no longer needed.
pub struct ProcessMemoryAllocator {
  priv index : @io.SharedDataIndex
  priv facade_cache : FacadeDataCache
  priv mut address : Int64
}

///|
pub fn ProcessMemoryAllocator::new(
  config : @storage.StorageConfig,
) -> ProcessMemoryAllocator raise {
  let storage = @storage.Storage::new(config)
  let static_files = storage.get_static_files()
  let updatable_files = storage.get_updatable_files()
  let layout = @io.ContiguousDataLayout::new()
  ignore(storage.populate_layout_with_rtree(layout))
  ignore(storage.populate_layout_with_open_area_rtree(layout))
  storage.populate_layout(layout, static_files[:])
  storage.populate_layout(layout, updatable_files[:])

  let size = layout.get_size_of_layout()
  guard size <= 0x7fffffffffffffffUL else {
    raise @base.exception("Process memory layout is too large: \{size} bytes")
  }
  let address = @sys.mem_alloc_zeroed(size.reinterpret_as_int64())
  errdefer @sys.mem_free(address)
  let index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout, },
  ])
  storage.populate_static_data(index)
  storage.populate_updatable_data(index)
  { index, address, facade_cache: FacadeDataCache::new(), }
}

///|
pub impl ContiguousBlockAllocator for ProcessMemoryAllocator with fn get_index(
  self,
) {
  self.index
}

///|
pub extend ProcessMemoryAllocator with ContiguousBlockAllocator::{get_index}

///|
pub impl ContiguousBlockAllocator for ProcessMemoryAllocator with fn get_facade_cache(
  self,
) {
  Some(self.facade_cache)
}

///|
/// Releases process-local memory after the index and its block addresses are
/// no longer needed. Repeated calls are safe.
pub fn ProcessMemoryAllocator::close(self : ProcessMemoryAllocator) -> Unit {
  self.facade_cache.clear()
  if self.address != 0L {
    // Backends without native memory fail in the constructor before this call.
    @sys.mem_free(self.address) catch {
      _ => ()
    }
    self.address = 0L
  }
}
