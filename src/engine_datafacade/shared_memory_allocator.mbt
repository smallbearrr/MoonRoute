// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/shared_memory_allocator.hpp, src/engine/datafacade/shared_memory_allocator.cpp

///|
/// Owns the shared memory attachments backing the index. Call `close` after
/// the index and its block addresses are no longer needed.
pub struct SharedMemoryAllocator {
  priv index : @io.SharedDataIndex
  priv memory_regions : Array[@storage.SharedMemory]
  priv facade_cache : FacadeDataCache
}

///|
pub fn SharedMemoryAllocator::new(
  proj_ids : ArrayView[@storage.ProjID],
) -> SharedMemoryAllocator raise {
  SharedMemoryAllocator::attach(proj_ids, FacadeDataCache::new())
}

///|
/// Opens temporary attachments to one dataset generation, reusing decoded
/// facade data across attachments. Use the opener only while those regions
/// still belong to the same generation.
pub fn SharedMemoryAllocator::attachment_factory(
  proj_ids : ArrayView[@storage.ProjID],
) -> () -> SharedMemoryAllocator raise {
  let projects = proj_ids.to_array()
  let cache = FacadeDataCache::new()
  () => SharedMemoryAllocator::attach(projects[:], cache)
}

///|
fn SharedMemoryAllocator::attach(
  proj_ids : ArrayView[@storage.ProjID],
  facade_cache : FacadeDataCache,
) -> SharedMemoryAllocator raise {
  let regions : Array[@io.AllocatedRegion] = []
  let memory_regions : Array[@storage.SharedMemory] = []
  errdefer (detach_regions(memory_regions) catch { _ => () })
  for proj_id in proj_ids {
    @base.Log::new(@base.LogDebug)
    .write("Loading new data for region \{proj_id.to_int()}")
    .flush()
    // The region-existence assertion is debug-only. Opening reports failures.
    let memory = @storage.make_shared_memory(proj_id)
    memory_regions.push(memory)
    let address = memory.ptr()
    let (layout, layout_size) = read_shared_layout(address, memory.size())
    // Rebase in Int64 so blocks can be addressed beyond 2 GiB. Read from the
    // resulting block address with shm_read and a zero Int32 offset.
    regions.push({ memory_ptr: (address + layout_size).to_uint64(), layout, })
  }
  { index: @io.SharedDataIndex::new(regions), memory_regions, facade_cache, }
}

///|
fn read_shared_layout(
  address : Int64,
  segment_size : UInt64,
) -> (@io.ContiguousDataLayout, Int64) raise {
  // Only the layout buffer and reader position need to fit in Int32.
  let limit = segment_size.min(2147483647UL).to_int64()
  for size = 4096L.min(limit) {
    let n = size.to_int()
    let bytes = Bytes::make(n, 0)
    @sys.shm_read(address, 0, bytes, n)
    let reader = @io.BufferReader::new(bytes)
    // A short read can leave a partly populated layout. Start fresh on retry.
    let layout = @io.ContiguousDataLayout::new()
    @io.read(reader, layout) catch {
      @base.RuntimeError::RuntimeError(@base.UnexpectedEndOfFile, _) if size <
        limit => continue (size * 2L).min(limit)
      error => raise error
    }
    break (layout, reader.get_position().to_int64())
  }
}

///|
pub impl ContiguousBlockAllocator for SharedMemoryAllocator with fn get_index(
  self,
) {
  self.index
}

///|
pub impl ContiguousBlockAllocator for SharedMemoryAllocator with fn get_facade_cache(
  self,
) {
  Some(self.facade_cache)
}

///|
pub extend SharedMemoryAllocator with ContiguousBlockAllocator::{get_index}

///|
/// Detaches the regions. If a detach fails, this raises the first error and
/// retains failed attachments for a subsequent call.
pub fn SharedMemoryAllocator::close(self : SharedMemoryAllocator) -> Unit raise {
  detach_regions(self.memory_regions)
}

///|
fn detach_regions(memory_regions : Array[@storage.SharedMemory]) -> Unit raise {
  let mut first_error : Error? = None
  memory_regions.retain(memory => {
    try {
      memory.close()
      false
    } catch {
      error => {
        if first_error is None {
          first_error = Some(error)
        }
        true
      }
    }
  })
  if first_error is Some(error) {
    raise error
  }
}
