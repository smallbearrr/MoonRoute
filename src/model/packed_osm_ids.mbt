// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/packed_osm_ids.hpp

///|
pub const PACKED_OSM_ID_BITS : Int32 = 40

///|
pub const MAX_PACKED_OSM_NODE_ID : UInt64 = (1UL << PACKED_OSM_ID_BITS) - 1UL

///|
pub struct PackedOSMIDs {
  mut values : @ds.PackedVector[@base.OSMNodeID]
}

///|
pub type PackedOSMIDsView = PackedOSMIDs

///|
pub fn PackedOSMIDs::new() -> PackedOSMIDs raise @base.Exception {
  { values: @ds.PackedVector::new(width=PACKED_OSM_ID_BITS), }
}

///|
pub fn PackedOSMIDs::push_back(
  self : PackedOSMIDs,
  id : @base.OSMNodeID,
) -> Unit raise @base.Exception {
  self.values.push_back(id)
}

///|
pub fn PackedOSMIDs::size(self : PackedOSMIDs) -> Int32 {
  self.values.size()
}

///|
/// Like `PackedVector::swap`, exchange storage and size in constant time.
pub fn PackedOSMIDs::swap(self : PackedOSMIDs, other : PackedOSMIDs) -> Unit {
  let values = self.values
  self.values = other.values
  other.values = values
}

///|
#alias("_[_]")
pub fn PackedOSMIDs::get(self : PackedOSMIDs, index : Int32) -> @base.OSMNodeID {
  self.values[index]
}

///|
pub fn PackedOSMIDs::write(
  self : PackedOSMIDs,
  writer : @ds.ArchiveWriter,
  name : String,
) -> Unit raise {
  self.values.write(writer, name)
}

///|
pub fn PackedOSMIDs::read(
  reader : @ds.ArchiveReader,
  name : String,
) -> PackedOSMIDs raise {
  { values: @ds.PackedVector::read(reader, name, width=PACKED_OSM_ID_BITS), }
}

///|
pub fn checkPackedOSMNodeIdFits(
  id : @base.OSMNodeID,
) -> Unit raise @base.Exception {
  let raw = id.value()
  if raw > MAX_PACKED_OSM_NODE_ID {
    raise @base.exception(
      "Node ID \{raw} exceeds the \{PACKED_OSM_ID_BITS}-bit packed storage limit (\{MAX_PACKED_OSM_NODE_ID}). Increase PACKED_OSM_ID_BITS.",
    )
  }
}
