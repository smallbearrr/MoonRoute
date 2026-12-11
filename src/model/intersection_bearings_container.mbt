// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection_bearings_container.hpp

///|
pub struct IntersectionBearingsContainer {
  values : Array[@base.DiscreteBearing]
  node_to_class_id : Array[@base.BearingClassID]
  ranges : @ds.RangeTable
}

///|
pub type IntersectionBearingsView = IntersectionBearingsContainer

///|
pub type GetBearingClass = (IntersectionBearingsContainer, @base.NodeID) -> BearingClass

///|
pub fn IntersectionBearingsContainer::default() -> IntersectionBearingsContainer raise @base.Exception {
  { values: [], node_to_class_id: [], ranges: @ds.RangeTable::default(), }
}

///|
pub fn IntersectionBearingsContainer::new(
  node_to_class_id : Array[@base.BearingClassID],
  bearing_classes : Array[BearingClass],
) -> IntersectionBearingsContainer raise @base.Exception {
  let values : Array[@base.DiscreteBearing] = []
  let lengths : Array[UInt32] = []
  for bearing_class in bearing_classes {
    let bearings = bearing_class.getAvailableBearings()
    lengths.push(bearings.length().reinterpret_as_uint())
    values.append(bearings)
  }
  { values, node_to_class_id, ranges: @ds.RangeTable::new(lengths), }
}

///|
pub fn IntersectionBearingsContainer::from_arrays(
  values : Array[@base.DiscreteBearing],
  node_to_class_id : Array[@base.BearingClassID],
  ranges : @ds.RangeTable,
) -> IntersectionBearingsContainer {
  { values, node_to_class_id, ranges, }
}

///|
pub fn IntersectionBearingsContainer::get_bearing_class(
  self : IntersectionBearingsContainer,
  node : @base.NodeID,
) -> BearingClass {
  let class_id = self.node_to_class_id[node.reinterpret_as_int()]
  let range = self.ranges.get_range(class_id)
  let result = BearingClass::new()
  for index in range.iter() {
    result.add(self.values[index.reinterpret_as_int()])
  }
  result
}

///|
pub fn IntersectionBearingsContainer::write(
  self : IntersectionBearingsContainer,
  writer : @ds.ArchiveWriter,
  name : String,
) -> Unit raise {
  (writer.write_words64)(name + "/bearing_values.meta", [
    self.values.length().to_uint64(),
  ])
  let bearing_bytes : Array[Byte] = []
  for value in self.values {
    bearing_bytes.push((value.to_uint() & 0xffU).to_byte())
    bearing_bytes.push((value.to_uint() >> 8).to_byte())
  }
  (writer.write_bytes)(
    name + "/bearing_values",
    Bytes::from_array(bearing_bytes),
  )
  (writer.write_words64)(name + "/node_to_class_id.meta", [
    self.node_to_class_id.length().to_uint64(),
  ])
  (writer.write_words32)(name + "/node_to_class_id", self.node_to_class_id)
  self.ranges.write(writer, name + "/class_id_to_ranges")
}

///|
pub fn IntersectionBearingsContainer::read(
  reader : @ds.ArchiveReader,
  name : String,
) -> IntersectionBearingsContainer raise {
  let value_count = (reader.read_words64)(name + "/bearing_values.meta", 1)[0].to_int()
  let bearing_bytes = (reader.read_bytes)(name + "/bearing_values")
  if bearing_bytes.length() != value_count * 2 {
    raise @base.exception("invalid bearing value size")
  }
  let values : Array[@base.DiscreteBearing] = []
  for index in 0..<value_count {
    let low = bearing_bytes[index * 2].to_uint()
    let high = bearing_bytes[index * 2 + 1].to_uint()
    values.push((low | (high << 8)).to_uint16())
  }
  let node_count = (reader.read_words64)(name + "/node_to_class_id.meta", 1)[0].to_int()
  let node_to_class_id = (reader.read_words32)(
    name + "/node_to_class_id",
    node_count,
  )
  let ranges = @ds.RangeTable::read(reader, name + "/class_id_to_ranges")
  { values, node_to_class_id, ranges, }
}
