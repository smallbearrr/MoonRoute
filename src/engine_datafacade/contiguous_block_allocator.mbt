// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/contiguous_block_allocator.hpp

///|
/// Provides access to the allocator's shared data index.
pub(open) trait ContiguousBlockAllocator {
  fn get_index(Self) -> @io.SharedDataIndex
}
