// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection_bearings_container.hpp

///|
pub struct IntersectionBearingsContainer {
  values : Array[@base.DiscreteBearing]
  node_to_class_id : Array[@base.BearingClassID]
  mut ranges : @ds.RangeTable
  mut archive_view_lengths : (Int32, Int32, Int32)?
}

///|
pub type IntersectionBearingsView = IntersectionBearingsContainer

///|
pub type GetBearingClass = (IntersectionBearingsContainer, @base.NodeID) -> BearingClass

///|
pub fn IntersectionBearingsContainer::default() -> IntersectionBearingsContainer raise @base.Exception {
  {
    values: [],
    node_to_class_id: [],
    ranges: @ds.RangeTable::default(),
    archive_view_lengths: None,
  }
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
  {
    values,
    node_to_class_id,
    ranges: @ds.RangeTable::new(lengths),
    archive_view_lengths: None,
  }
}

///|
pub fn IntersectionBearingsContainer::from_arrays(
  values : Array[@base.DiscreteBearing],
  node_to_class_id : Array[@base.BearingClassID],
  ranges : @ds.RangeTable,
) -> IntersectionBearingsContainer {
  { values, node_to_class_id, ranges, archive_view_lengths: None, }
}

///|
fn IntersectionBearingsContainer::archive_lengths(
  self : IntersectionBearingsContainer,
) -> (Int32, Int32, Int32) {
  self.archive_view_lengths.unwrap_or(
    (
      self.values.length(),
      self.node_to_class_id.length(),
      self.ranges.block_offsets.length(),
    ),
  )
}

///|
pub fn IntersectionBearingsContainer::get_bearing_class(
  self : IntersectionBearingsContainer,
  node : @base.NodeID,
) -> BearingClass {
  let (value_count, node_count, _) = self.archive_lengths()
  let class_id = self.node_to_class_id[:node_count][node.reinterpret_as_int()]
  let range = self.ranges.get_range(class_id)
  let result = BearingClass::new()
  for index in range.iter() {
    result.add(self.values[:value_count][index.reinterpret_as_int()])
  }
  result
}

///|
pub fn IntersectionBearingsContainer::write(
  self : IntersectionBearingsContainer,
  writer : @ds.ArchiveWriter,
  name : String,
) -> Unit raise {
  let (value_count, node_count, block_count) = self.archive_lengths()
  (writer.write_words64)(name + "/bearing_values.meta", [
    value_count.to_uint64(),
  ])
  let bearing_bytes : Array[Byte] = []
  for value in self.values[:value_count] {
    bearing_bytes.push((value.to_uint() & 0xffU).to_byte())
    bearing_bytes.push((value.to_uint() >> 8).to_byte())
  }
  (writer.write_bytes)(
    name + "/bearing_values",
    Bytes::from_array(bearing_bytes),
  )
  (writer.write_words64)(name + "/node_to_class_id.meta", [
    node_count.to_uint64(),
  ])
  (writer.write_words32)(
    name + "/node_to_class_id",
    self.node_to_class_id[:node_count],
  )
  let ranges = self.ranges
  if self.archive_view_lengths is Some(_) {
    @ds.RangeTable::new_encoded(
      block_size=ranges.block_size(),
      ranges.block_offsets[:block_count].to_owned(),
      ranges.diff_blocks[:block_count].map(block => {
        block[:ranges.block_size()].to_owned()
      }),
      ranges.sum_lengths,
    ).write(writer, name + "/class_id_to_ranges")
  } else {
    ranges.write(writer, name + "/class_id_to_ranges")
  }
}

///|
pub fn IntersectionBearingsContainer::read(
  reader : @ds.ArchiveReader,
  name : String,
  block_size~ : Int32 = 16,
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
  let ranges = @ds.RangeTable::read(
    reader,
    name + "/class_id_to_ranges",
    block_size~,
  )
  { values, node_to_class_id, ranges, archive_view_lengths: None, }
}
