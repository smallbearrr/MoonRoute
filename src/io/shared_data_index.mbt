// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/shared_data_index.hpp

///|
pub(all) struct AllocatedRegion {
  memory_ptr : UInt64
  layout : &BaseDataLayout
}

///|
/// Looks up named blocks across one or more memory regions.
pub struct SharedDataIndex {
  priv regions : Array[AllocatedRegion]
  priv block_to_region : Map[String, Int32]
}

///|
pub fn SharedDataIndex::default() -> SharedDataIndex {
  SharedDataIndex::new([])
}

///|
/// When multiple regions contain the same name, lookups use the last region.
pub fn SharedDataIndex::new(
  regions : Array[AllocatedRegion],
) -> SharedDataIndex {
  let regions = regions.copy()
  let block_to_region = Map([])
  for index, region in regions {
    for name in region.layout.list("") {
      block_to_region[name] = index
    }
  }
  { regions, block_to_region, }
}

///|
/// Lists matches in region order, including duplicates across regions.
pub fn SharedDataIndex::list(
  self : SharedDataIndex,
  name_prefix : String,
) -> Array[String] {
  let names = []
  for region in self.regions {
    names.append(region.layout.list(name_prefix)[:])
  }
  names
}

///|
/// Returns the block's byte address in the same coordinate system as `memory_ptr`.
pub fn SharedDataIndex::get_block_ptr(
  self : SharedDataIndex,
  name : String,
) -> UInt64 raise {
  let region = self.get_block_region(name)
  region.layout.get_block_ptr(region.memory_ptr, name)
}

///|
pub fn SharedDataIndex::get_block_entries(
  self : SharedDataIndex,
  name : String,
) -> UInt64 raise {
  self.get_block_region(name).layout.get_block_entries(name)
}

///|
pub fn SharedDataIndex::get_block_size(
  self : SharedDataIndex,
  name : String,
) -> UInt64 raise {
  self.get_block_region(name).layout.get_block_size(name)
}

///|
fn SharedDataIndex::get_block_region(
  self : SharedDataIndex,
  name : String,
) -> AllocatedRegion raise {
  match self.block_to_region.get(name) {
    Some(index) => self.regions[index]
    None => raise missing_data_block(name)
  }
}

///|
#callsite(autofill(loc))
fn missing_data_block(name : String, loc~ : SourceLoc) -> @base.Exception {
  @base.exception("data block \{name} not found \{loc}")
}
