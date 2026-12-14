// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/contiguous_block_allocator.hpp

///|
/// Provides access to the allocator's shared data index.
pub(open) trait ContiguousBlockAllocator {
  fn get_index(Self) -> @io.SharedDataIndex
  fn get_facade_cache(Self) -> FacadeDataCache? = _
}

///|
impl ContiguousBlockAllocator with fn get_facade_cache(_self) {
  None
}

///|
/// Holds the common views and graph data for one allocator's dataset.
pub struct FacadeDataCache {
  priv mut base : CommonFacadeData?
  priv ch : Map[String, QueryGraphBlocks]
  priv mut mld : MLDGraphData?
}

///|
fn FacadeDataCache::new() -> Self {
  { base: None, ch: Map([]), mld: None, }
}

///|
fn FacadeDataCache::clear(self : Self) -> Unit {
  self.base = None
  self.ch.clear()
  self.mld = None
}
