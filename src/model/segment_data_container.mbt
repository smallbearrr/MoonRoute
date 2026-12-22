// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/segment_data_container.hpp

///|
pub type DirectionalGeometryID = UInt32

///|
pub type SegmentOffset = UInt32

///|
pub type SegmentNodeVector = Array[@base.NodeID]

///|
pub type SegmentWeightVector = @ds.PackedVector[@base.SegmentWeight]

///|
pub type SegmentDurationVector = @ds.PackedVector[@base.SegmentDuration]

///|
pub type SegmentDatasourceVector = Array[@base.DatasourceID]

///|
pub struct SegmentDataContainerImpl {
  index : Array[UInt32]
  nodes : SegmentNodeVector
  mut forward_weights : SegmentWeightVector
  mut reverse_weights : SegmentWeightVector
  mut forward_durations : SegmentDurationVector
  mut reverse_durations : SegmentDurationVector
  forward_datasources : SegmentDatasourceVector
  reverse_datasources : SegmentDatasourceVector
  mut archive_view_lengths : (Int32, Int32, Int32, Int32)?
}

///|
pub type SegmentDataContainer = SegmentDataContainerImpl

///|
pub type SegmentDataView = SegmentDataContainerImpl

///|
pub fn SegmentDataContainerImpl::default() -> SegmentDataContainerImpl raise @base.Exception {
  let forward_weights : SegmentWeightVector = @ds.PackedVector::new(
    width=@base.SEGMENT_WEIGHT_BITS,
  )
  let reverse_weights : SegmentWeightVector = @ds.PackedVector::new(
    width=@base.SEGMENT_WEIGHT_BITS,
  )
  let forward_durations : SegmentDurationVector = @ds.PackedVector::new(
    width=@base.SEGMENT_DURATION_BITS,
  )
  let reverse_durations : SegmentDurationVector = @ds.PackedVector::new(
    width=@base.SEGMENT_DURATION_BITS,
  )
  SegmentDataContainerImpl::new(
    ([] : Array[UInt32]),
    ([] : SegmentNodeVector),
    forward_weights,
    reverse_weights,
    forward_durations,
    reverse_durations,
    ([] : SegmentDatasourceVector),
    ([] : SegmentDatasourceVector),
  )
}

///|
pub fn SegmentDataContainerImpl::new(
  index : Array[UInt32],
  nodes : SegmentNodeVector,
  forward_weights : SegmentWeightVector,
  reverse_weights : SegmentWeightVector,
  forward_durations : SegmentDurationVector,
  reverse_durations : SegmentDurationVector,
  forward_datasources : SegmentDatasourceVector,
  reverse_datasources : SegmentDatasourceVector,
) -> SegmentDataContainerImpl {
  {
    index,
    nodes,
    forward_weights,
    reverse_weights,
    forward_durations,
    reverse_durations,
    forward_datasources,
    reverse_datasources,
    archive_view_lengths: None,
  }
}

///|
fn SegmentDataContainerImpl::archive_lengths(
  self : SegmentDataContainerImpl,
) -> (Int32, Int32, Int32, Int32) {
  self.archive_view_lengths.unwrap_or(
    (
      self.index.length(),
      self.nodes.length(),
      self.forward_datasources.length(),
      self.reverse_datasources.length(),
    ),
  )
}

///|
fn SegmentDataContainerImpl::index_view(
  self : SegmentDataContainerImpl,
) -> ArrayView[UInt32] {
  let (count, _, _, _) = self.archive_lengths()
  self.index[:count]
}

///|
/// A directional slice that reads and writes the container's backing storage.
pub struct SegmentRange[T] {
  start : Int32
  count : Int32
  stride : Int32
  read : (Int32) -> T
  write : (Int32, T) -> Unit
}

///|
/// Read-only access to one directional geometry without allocating range
/// closures. The storage values are shared with the container.
pub struct DirectionalSegmentView {
  priv nodes : SegmentNodeVector
  priv weights : SegmentWeightVector
  priv durations : SegmentDurationVector
  priv datasources : SegmentDatasourceVector
  priv node_start : Int32
  priv segment_start : Int32
  priv stride : Int32
  priv node_count : Int32
  priv segment_count : Int32
}

///|
pub fn DirectionalSegmentView::node_count(
  self : DirectionalSegmentView,
) -> Int32 {
  self.node_count
}

///|
pub fn DirectionalSegmentView::segment_count(
  self : DirectionalSegmentView,
) -> Int32 {
  self.segment_count
}

///|
fn DirectionalSegmentView::check_node_index(
  self : DirectionalSegmentView,
  index : Int32,
) -> Unit {
  if index < 0 || index >= self.node_count {
    abort("directional segment view node index out of bounds")
  }
}

///|
fn DirectionalSegmentView::check_segment_index(
  self : DirectionalSegmentView,
  index : Int32,
) -> Unit {
  if index < 0 || index >= self.segment_count {
    abort("directional segment view segment index out of bounds")
  }
}

///|
pub fn DirectionalSegmentView::node(
  self : DirectionalSegmentView,
  index : Int32,
) -> @base.NodeID {
  self.check_node_index(index)
  self.nodes[self.node_start + index * self.stride]
}

///|
pub fn DirectionalSegmentView::weight(
  self : DirectionalSegmentView,
  index : Int32,
) -> @base.SegmentWeight {
  self.check_segment_index(index)
  self.weights[self.segment_start + index * self.stride]
}

///|
pub fn DirectionalSegmentView::duration(
  self : DirectionalSegmentView,
  index : Int32,
) -> @base.SegmentDuration {
  self.check_segment_index(index)
  self.durations[self.segment_start + index * self.stride]
}

///|
pub fn DirectionalSegmentView::datasource(
  self : DirectionalSegmentView,
  index : Int32,
) -> @base.DatasourceID {
  self.check_segment_index(index)
  self.datasources[self.segment_start + index * self.stride]
}

///|
pub fn[T] SegmentRange::length(self : SegmentRange[T]) -> Int32 {
  self.count
}

///|
#alias("_[_]")
pub fn[T] SegmentRange::get(self : SegmentRange[T], index : Int32) -> T {
  if index < 0 || index >= self.count {
    abort("segment range index out of bounds")
  }
  (self.read)(self.start + index * self.stride)
}

///|
#alias("_[_]=_")
pub fn[T] SegmentRange::set(
  self : SegmentRange[T],
  index : Int32,
  value : T,
) -> Unit {
  if index < 0 || index >= self.count {
    abort("segment range index out of bounds")
  }
  (self.write)(self.start + index * self.stride, value)
}

///|
pub fn[T] SegmentRange::at(
  self : SegmentRange[T],
  index : Int32,
) -> T raise @base.Exception {
  if index < 0 || index >= self.count {
    raise @base.exception("segment range index out of bounds")
  }
  (self.read)(self.start + index * self.stride)
}

///|
pub fn[T] SegmentRange::iter(self : SegmentRange[T]) -> Iter[T] {
  let mut index = 0
  Iter::new(() => {
    if index == self.count {
      None
    } else {
      let value = self[index]
      index += 1
      Some(value)
    }
  })
}

///|
fn SegmentDataContainerImpl::directional_view(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
  reverse : Bool,
) -> DirectionalSegmentView? {
  let geometry_id = id.reinterpret_as_int()
  let (
    index_count,
    node_count,
    forward_datasource_count,
    reverse_datasource_count,
  ) = self.archive_lengths()
  if geometry_id < 0 || index_count < 2 || geometry_id >= index_count - 1 {
    return None
  }
  if index_count > self.index.length() ||
    node_count > self.nodes.length() ||
    forward_datasource_count > self.forward_datasources.length() ||
    reverse_datasource_count > self.reverse_datasources.length() {
    return None
  }
  let first = self.index[geometry_id].reinterpret_as_int()
  let last = self.index[geometry_id + 1].reinterpret_as_int()
  if first < 0 || last < first || last > node_count {
    return None
  }
  let segment_count = last - first - 1
  if segment_count < 0 {
    return None
  }
  if self.forward_weights.size() < last ||
    self.reverse_weights.size() < last ||
    self.forward_durations.size() < last ||
    self.reverse_durations.size() < last {
    return None
  }
  let datasource_count = if reverse {
    reverse_datasource_count
  } else {
    forward_datasource_count
  }
  if datasource_count < last {
    return None
  }
  {
    nodes: self.nodes,
    weights: if reverse {
      self.reverse_weights
    } else {
      self.forward_weights
    },
    durations: if reverse {
      self.reverse_durations
    } else {
      self.forward_durations
    },
    datasources: if reverse {
      self.reverse_datasources
    } else {
      self.forward_datasources
    },
    node_start: if reverse {
      last - 1
    } else {
      first
    },
    segment_start: if reverse {
      last - 2
    } else {
      first + 1
    },
    stride: if reverse {
      -1
    } else {
      1
    },
    node_count: last - first,
    segment_count,
  }
  |> Some
}

///|
pub fn SegmentDataContainerImpl::get_directional_view(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
  reverse : Bool,
) -> DirectionalSegmentView? {
  self.directional_view(id, reverse)
}

///|
fn[T] make_segment_range(
  first : UInt32,
  last : UInt32,
  reverse : Bool,
  read : (Int32) -> T,
  write : (Int32, T) -> Unit,
) -> SegmentRange[T] {
  let first = first.reinterpret_as_int()
  let last = last.reinterpret_as_int()
  {
    start: if reverse {
      last - 1
    } else {
      first
    },
    count: last - first,
    stride: if reverse {
      -1
    } else {
      1
    },
    read,
    write,
  }
}

///|
fn[T] segment_range(
  values : Array[T],
  first : UInt32,
  last : UInt32,
  reverse~ : Bool = false,
) -> SegmentRange[T] {
  make_segment_range(first, last, reverse, i => values[i], (i, value) => {
    values[i] = value
  })
}

///|
fn[T : @ds.PackedValue] segment_packed_range(
  values : @ds.PackedVector[T],
  first : UInt32,
  last : UInt32,
  reverse~ : Bool = false,
) -> SegmentRange[T] {
  make_segment_range(first, last, reverse, i => values[i], (i, value) => {
    values[i] = value
  })
}

///|
pub fn SegmentDataContainerImpl::get_forward_geometry(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.NodeID] {
  segment_range(
    self.nodes,
    self.index_view()[id.reinterpret_as_int()],
    self.index_view()[id.reinterpret_as_int() + 1],
  )
}

///|
pub fn SegmentDataContainerImpl::get_reverse_geometry(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.NodeID] {
  segment_range(
    self.nodes,
    self.index_view()[id.reinterpret_as_int()],
    self.index_view()[id.reinterpret_as_int() + 1],
    reverse=true,
  )
}

///|
pub fn SegmentDataContainerImpl::get_forward_weights(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.SegmentWeight] {
  segment_packed_range(
    self.forward_weights,
    self.index_view()[id.reinterpret_as_int()] + 1U,
    self.index_view()[id.reinterpret_as_int() + 1],
  )
}

///|
pub fn SegmentDataContainerImpl::get_reverse_weights(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.SegmentWeight] {
  segment_packed_range(
    self.reverse_weights,
    self.index_view()[id.reinterpret_as_int()],
    self.index_view()[id.reinterpret_as_int() + 1] - 1U,
    reverse=true,
  )
}

///|
pub fn SegmentDataContainerImpl::get_forward_durations(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.SegmentDuration] {
  segment_packed_range(
    self.forward_durations,
    self.index_view()[id.reinterpret_as_int()] + 1U,
    self.index_view()[id.reinterpret_as_int() + 1],
  )
}

///|
pub fn SegmentDataContainerImpl::get_reverse_durations(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.SegmentDuration] {
  segment_packed_range(
    self.reverse_durations,
    self.index_view()[id.reinterpret_as_int()],
    self.index_view()[id.reinterpret_as_int() + 1] - 1U,
    reverse=true,
  )
}

///|
pub fn SegmentDataContainerImpl::get_forward_datasources(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.DatasourceID] {
  segment_range(
    self.forward_datasources,
    self.index_view()[id.reinterpret_as_int()] + 1U,
    self.index_view()[id.reinterpret_as_int() + 1],
  )
}

///|
pub fn SegmentDataContainerImpl::get_reverse_datasources(
  self : SegmentDataContainerImpl,
  id : DirectionalGeometryID,
) -> SegmentRange[@base.DatasourceID] {
  segment_range(
    self.reverse_datasources,
    self.index_view()[id.reinterpret_as_int()],
    self.index_view()[id.reinterpret_as_int() + 1] - 1U,
    reverse=true,
  )
}

///|
pub fn SegmentDataContainerImpl::get_number_of_geometries(
  self : SegmentDataContainerImpl,
) -> Int32 {
  self.index_view().length() - 1
}

///|
pub fn SegmentDataContainerImpl::get_number_of_segments(
  self : SegmentDataContainerImpl,
) -> Int32 {
  self.forward_weights.size()
}

///|
pub fn SegmentDataContainerImpl::write(
  self : SegmentDataContainerImpl,
  writer : @ds.ArchiveWriter,
  name : String,
) -> Unit raise {
  let (index_count, node_count, forward_count, reverse_count) = self.archive_lengths()
  write_segment_words32(writer, name + "/index", self.index[:index_count])
  write_segment_words32(writer, name + "/nodes", self.nodes[:node_count])
  self.forward_weights.write(writer, name + "/forward_weights")
  self.reverse_weights.write(writer, name + "/reverse_weights")
  self.forward_durations.write(writer, name + "/forward_durations")
  self.reverse_durations.write(writer, name + "/reverse_durations")
  write_segment_bytes(
    writer,
    name + "/forward_data_sources",
    self.forward_datasources[:forward_count],
  )
  write_segment_bytes(
    writer,
    name + "/reverse_data_sources",
    self.reverse_datasources[:reverse_count],
  )
}

///|
pub fn SegmentDataContainerImpl::read(
  reader : @ds.ArchiveReader,
  name : String,
) -> SegmentDataContainerImpl raise {
  {
    index: read_segment_words32(reader, name + "/index"),
    nodes: read_segment_words32(reader, name + "/nodes"),
    forward_weights: @ds.PackedVector::read(
      reader,
      name + "/forward_weights",
      width=@base.SEGMENT_WEIGHT_BITS,
    ),
    reverse_weights: @ds.PackedVector::read(
      reader,
      name + "/reverse_weights",
      width=@base.SEGMENT_WEIGHT_BITS,
    ),
    forward_durations: @ds.PackedVector::read(
      reader,
      name + "/forward_durations",
      width=@base.SEGMENT_DURATION_BITS,
    ),
    reverse_durations: @ds.PackedVector::read(
      reader,
      name + "/reverse_durations",
      width=@base.SEGMENT_DURATION_BITS,
    ),
    forward_datasources: read_segment_bytes(
      reader,
      name + "/forward_data_sources",
    ),
    reverse_datasources: read_segment_bytes(
      reader,
      name + "/reverse_data_sources",
    ),
    archive_view_lengths: None,
  }
}

///|
fn write_segment_words32(
  writer : @ds.ArchiveWriter,
  name : String,
  values : ArrayView[UInt32],
) -> Unit raise {
  (writer.write_words64)(name + ".meta", [values.length().to_uint64()])
  (writer.write_words32)(name, values)
}

///|
fn read_segment_words32(
  reader : @ds.ArchiveReader,
  name : String,
) -> Array[UInt32] raise {
  let count = (reader.read_words64)(name + ".meta", 1)[0].to_int()
  (reader.read_words32)(name, count)
}

///|
fn write_segment_bytes(
  writer : @ds.ArchiveWriter,
  name : String,
  values : ArrayView[Byte],
) -> Unit raise {
  (writer.write_words64)(name + ".meta", [values.length().to_uint64()])
  (writer.write_bytes)(name, Bytes::from_array(values))
}

///|
fn read_segment_bytes(
  reader : @ds.ArchiveReader,
  name : String,
) -> Array[Byte] raise {
  let count = (reader.read_words64)(name + ".meta", 1)[0].to_int()
  let values = (reader.read_bytes)(name)
  if values.length() != count {
    raise @base.exception("invalid segment datasource vector size")
  }
  values.to_array()
}

///|
test "segment ranges preserve captured packed storage on replacement" {
  let original : SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [10U, 11U, 12U, 13U].map(@base.to_alias),
  )
  let data = SegmentDataContainerImpl::new(
    [0U, 1U, 4U],
    [100U, 101U, 102U, 103U],
    original,
    original,
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_DURATION_BITS,
      [20U, 21U, 22U, 23U].map(@base.to_alias),
    ),
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_DURATION_BITS,
      [30U, 31U, 32U, 33U].map(@base.to_alias),
    ),
    [1, 2, 3, 4],
    [5, 6, 7, 8],
  )
  let old_range = data.get_forward_weights(1U)
  data.forward_weights = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [90U, 91U, 92U, 93U].map(@base.to_alias),
  )
  assert_eq(old_range.iter().map(value => value.value()).to_array(), [12U, 13U])
  assert_eq(
    data.get_forward_weights(1U).iter().map(value => value.value()).to_array(),
    [92U, 93U],
  )
}

///|
test "logical archive datasource length preserves both old directional getters" {
  let weights : SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [10U, 11U, 12U].map(@base.to_alias),
  )
  let durations : SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [20U, 21U, 22U].map(@base.to_alias),
  )
  let data = SegmentDataContainerImpl::new(
    [0U, 3U],
    [100U, 101U, 102U],
    weights,
    weights,
    durations,
    durations,
    [7, 8, 9],
    [17, 18, 19],
  )
  // The archive exposes two datasource slots while the backing arrays retain
  // their physical capacity. The geometry still consumes slots 1 and 2 in
  // the forward direction and slots 1 and 0 in reverse.
  data.archive_view_lengths = Some((2, 3, 2, 2))
  let forward_old = data.get_forward_datasources(0U)
  let reverse_old = data.get_reverse_datasources(0U)
  assert_eq(forward_old.iter().to_array(), [8, 9])
  assert_eq(reverse_old.iter().to_array(), [18, 17])
  assert_true(data.get_directional_view(0U, false) is None)
  assert_true(data.get_directional_view(0U, true) is None)
  assert_eq(forward_old[0], 8)
  assert_eq(forward_old[1], 9)
  assert_eq(reverse_old[0], 18)
  assert_eq(reverse_old[1], 17)
}
