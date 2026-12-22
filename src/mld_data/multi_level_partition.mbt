// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/multi_level_partition.hpp

///|
const MAX_PARTITION_LEVELS = 16

///|
const PARTITION_BITS = 64

///|
pub(all) struct LevelData {
  mut num_level : UInt32
  mut lidx_to_offset : Array[Byte]
  mut lidx_to_mask : Array[@base.PartitionID]
  mut bit_to_level : Array[@base.LevelID]
  mut lidx_to_children_offsets : Array[UInt32]
}

///|
pub type LevelDataPtr = LevelData?

///|
pub trait PartitionStorage {
  fn level_data(Self) -> LevelData?
  fn partition(Self) -> ArrayView[@base.PartitionID]
  fn children(Self) -> ArrayView[@base.CellID]
  fn load(Self, LevelData, Array[@base.PartitionID], Array[@base.CellID]) -> Unit raise @base.Exception
}

///|
pub(open) trait PartitionerSerialization {
  fn read_archive(Self, @io.TarFileReader, String) -> Unit raise
  fn write_archive(Self, @io.TarFileWriter, String) -> Unit raise
}

///|
pub struct MultiLevelPartitionImpl {
  priv mut level_data : LevelData
  priv mut partition : Array[@base.PartitionID]
  priv mut cell_to_children : Array[@base.CellID]
}

///|
pub type MultiLevelPartition = MultiLevelPartitionImpl

///|
pub struct MultiLevelPartitionView {
  priv level_data : LevelDataPtr
  priv partition : @base.VectorView[@base.PartitionID]
  priv cell_to_children : @base.VectorView[@base.CellID]
}

///|
fn level_id_to_index(level : @base.LevelID) -> Int32 {
  level.to_int() - 1
}

///|
fn make_level_offsets(
  cell_counts : ArrayView[UInt32],
) -> Array[Byte] raise @base.Exception {
  // The extra offset marks the end of the last packed level.
  let offsets = Array::make(MAX_PARTITION_LEVELS, (0 : Byte))
  let mut sum_bits = 0
  for index, count in cell_counts {
    offsets[index] = sum_bits.to_byte()
    // ceil(log2(count + 1)) is the width of count, including powers of two.
    sum_bits += @base.msb(count.to_uint64()) + 1
    if sum_bits > PARTITION_BITS {
      raise @base.exception(
        "Can't pack the partition information at level \{index + 1} into a \{PARTITION_BITS}bit integer. Would require \{sum_bits} bits.",
      )
    }
  }
  offsets[cell_counts.length()] = sum_bits.to_byte()
  offsets
}

///|
fn low_bits_mask(bits : Int32) -> UInt64 {
  if bits == PARTITION_BITS {
    0xffffffffffffffffUL
  } else {
    (1UL << bits) - 1UL
  }
}

///|
fn make_level_masks(
  offsets : ArrayView[Byte],
  packed_levels : Int32,
) -> Array[@base.PartitionID] {
  let masks = Array::make(MAX_PARTITION_LEVELS - 1, 0UL)
  for i in 0..<packed_levels {
    masks[i] = low_bits_mask(offsets[i + 1].to_int()) ^
      low_bits_mask(offsets[i].to_int())
  }
  masks
}

///|
fn make_bit_to_level(
  offsets : ArrayView[Byte],
  packed_levels : Int32,
) -> Array[@base.LevelID] {
  let bits : Array[@base.LevelID] = Array::make(PARTITION_BITS, 0)
  for level in 1..<=packed_levels {
    let start = offsets[level - 1].to_int()
    for bit in start..<PARTITION_BITS {
      bits[bit] = level.to_byte()
    }
  }
  bits
}

///|
fn make_level_data(
  cell_counts : ArrayView[UInt32],
) -> LevelData raise @base.Exception {
  let packed_levels = cell_counts.length()
  let offsets = make_level_offsets(cell_counts)
  let masks = make_level_masks(offsets[:], packed_levels)
  let bits = make_bit_to_level(offsets[:], packed_levels)
  ignore(offsets.pop())
  {
    num_level: (packed_levels + 1).reinterpret_as_uint(),
    lidx_to_offset: offsets,
    lidx_to_mask: masks,
    bit_to_level: bits,
    lidx_to_children_offsets: Array::make(MAX_PARTITION_LEVELS - 1, 0U),
  }
}

///|
fn set_cell_id(
  level_data : LevelData,
  partition : Array[@base.PartitionID],
  level : @base.LevelID,
  node : Int32,
  cell_id : @base.CellID,
) -> Unit {
  let index = level_id_to_index(level)
  let offset = level_data.lidx_to_offset[index].to_int()
  let mask = level_data.lidx_to_mask[index]
  if offset < PARTITION_BITS {
    let shifted = cell_id.to_uint64() << offset
    partition[node] = (partition[node] & (0xffffffffffffffffUL ^ mask)) |
      shifted
  }
}

///|
fn get_cell_from(
  level_data : LevelData,
  packed : @base.PartitionID,
  level : @base.LevelID,
) -> @base.CellID {
  let index = level_id_to_index(level)
  let value = packed & level_data.lidx_to_mask[index]
  if value == 0UL {
    0U
  } else {
    (value >> level_data.lidx_to_offset[index].to_int()).to_uint()
  }
}

///|
pub fn MultiLevelPartitionImpl::new() -> MultiLevelPartitionImpl {
  {
    level_data: {
      num_level: 0U,
      lidx_to_offset: Array::make(MAX_PARTITION_LEVELS - 1, 0),
      lidx_to_mask: Array::make(MAX_PARTITION_LEVELS - 1, 0UL),
      bit_to_level: Array::make(PARTITION_BITS, 0),
      lidx_to_children_offsets: Array::make(MAX_PARTITION_LEVELS - 1, 0U),
    },
    partition: [],
    cell_to_children: [],
  }
}

///|
pub fn MultiLevelPartitionImpl::from_partitions(
  partitions : ArrayView[ArrayView[@base.CellID]],
  cell_counts : ArrayView[UInt32],
) -> MultiLevelPartitionImpl raise @base.Exception {
  guard partitions.length() > 0 else {
    raise @base.exception("partition list is empty")
  }
  guard partitions.length() == cell_counts.length() else {
    raise @base.exception("partition and cell count sizes differ")
  }
  guard partitions.length() < MAX_PARTITION_LEVELS else {
    raise @base.exception("too many partition levels")
  }
  let level_data = make_level_data(cell_counts)
  let num_nodes = partitions[0].length()
  guard num_nodes > 0 else {
    raise @base.exception("partition levels must contain nodes")
  }
  for level_partition in partitions {
    guard level_partition.length() == num_nodes else {
      raise @base.exception("partition levels have different node counts")
    }
  }
  let partition = Array::make(num_nodes + 1, 0UL)
  let permutation = Array::makei(num_nodes, node => node)
  for level_partition in partitions {
    permutation
    .mut_view()
    .stable_sort_by((a, b) => level_partition[a].compare(level_partition[b]))
  }
  let mut level = partitions.length().to_byte()
  for reverse_index in 0..<partitions.length() {
    let level_partition = partitions[partitions.length() - 1 - reverse_index]
    let mut last = level_partition[permutation[0]]
    let mut cell_id = 0U
    for node in permutation {
      let value = level_partition[node]
      if value != last {
        cell_id += 1U
        last = value
      }
      set_cell_id(level_data, partition, level, node, cell_id)
    }
    set_cell_id(level_data, partition, level, num_nodes, cell_id + 1U)
    level = level - 1
  }
  let children : Array[@base.CellID] = []
  for level_index in 0..<(partitions.length() - 1) {
    level_data.lidx_to_children_offsets[level_index + 1] = children
      .length()
      .reinterpret_as_uint()
    let parent = partitions[level_index + 1]
    let child_level = (level_index + 1).to_byte()
    let mut last_parent = parent[permutation[0]]
    children.push(
      get_cell_from(level_data, partition[permutation[0]], child_level),
    )
    for node in permutation {
      let value = parent[node]
      if value != last_parent {
        children.push(get_cell_from(level_data, partition[node], child_level))
        last_parent = value
      }
    }
    let last_node = permutation[permutation.length() - 1]
    children.push(
      get_cell_from(level_data, partition[last_node], child_level) + 1U,
    )
  }
  { level_data, partition, cell_to_children: children, }
}

///|
pub fn MultiLevelPartitionImpl::get_cell(
  self : MultiLevelPartitionImpl,
  level : @base.LevelID,
  node : @base.NodeID,
) -> @base.CellID {
  get_cell_from(
    self.level_data,
    self.partition[node.reinterpret_as_int()],
    level,
  )
}

///|
pub impl PartitionStorage for MultiLevelPartitionImpl with fn level_data(self) {
  Some(self.level_data)
}

///|
pub impl PartitionStorage for MultiLevelPartitionImpl with fn partition(self) {
  self.partition[:]
}

///|
pub impl PartitionStorage for MultiLevelPartitionImpl with fn children(self) {
  self.cell_to_children[:]
}

///|
pub impl PartitionStorage for MultiLevelPartitionImpl with fn load(
  self,
  level_data,
  partition,
  children,
) {
  self.level_data = level_data
  self.partition = partition
  self.cell_to_children = children
}

///|
pub fn MultiLevelPartitionImpl::get_query_level(
  self : MultiLevelPartitionImpl,
  start : @base.NodeID,
  target : @base.NodeID,
  node : @base.NodeID,
) -> @base.LevelID {
  let level_data = self.level_data
  let start_partition = self.partition[start.reinterpret_as_int()]
  let target_partition = self.partition[target.reinterpret_as_int()]
  let node_partition = self.partition[node.reinterpret_as_int()]
  highest_different_level(level_data, start_partition, node_partition).min(
    highest_different_level(level_data, target_partition, node_partition),
  )
}

///|
pub fn MultiLevelPartitionImpl::get_partition_id(
  self : MultiLevelPartitionImpl,
  node : @base.NodeID,
) -> @base.PartitionID {
  self.partition[node.reinterpret_as_int()]
}

///|
pub fn MultiLevelPartitionImpl::get_query_level_from_partition_ids(
  self : MultiLevelPartitionImpl,
  start : @base.PartitionID,
  target : @base.PartitionID,
  node : @base.PartitionID,
) -> @base.LevelID {
  highest_different_level(self.level_data, start, node).min(
    highest_different_level(self.level_data, target, node),
  )
}

///|
pub fn MultiLevelPartitionImpl::get_highest_different_level_from_partition_ids(
  self : MultiLevelPartitionImpl,
  first : @base.PartitionID,
  second : @base.PartitionID,
) -> @base.LevelID {
  highest_different_level(self.level_data, first, second)
}

///|
pub fn MultiLevelPartitionImpl::get_highest_different_level(
  self : MultiLevelPartitionImpl,
  first : @base.NodeID,
  second : @base.NodeID,
) -> @base.LevelID {
  let left = self.partition[first.reinterpret_as_int()]
  let right = self.partition[second.reinterpret_as_int()]
  highest_different_level(self.level_data, left, right)
}

///|
pub fn MultiLevelPartitionImpl::get_number_of_levels(
  self : MultiLevelPartitionImpl,
) -> Byte {
  self.level_data.num_level.to_byte()
}

///|
pub fn MultiLevelPartitionImpl::get_number_of_cells(
  self : MultiLevelPartitionImpl,
  level : @base.LevelID,
) -> UInt32 {
  self.get_cell(level, (self.partition.length() - 1).reinterpret_as_uint())
}

///|
pub fn MultiLevelPartitionImpl::begin_children(
  self : MultiLevelPartitionImpl,
  level : @base.LevelID,
  cell : @base.CellID,
) -> UInt32 {
  self.cell_to_children[child_index(self.level_data, level, cell)]
}

///|
pub fn MultiLevelPartitionImpl::end_children(
  self : MultiLevelPartitionImpl,
  level : @base.LevelID,
  cell : @base.CellID,
) -> UInt32 {
  self.cell_to_children[child_index(self.level_data, level, cell) + 1]
}

///|
fn highest_different_level(
  level_data : LevelData,
  left : @base.PartitionID,
  right : @base.PartitionID,
) -> @base.LevelID {
  if left == right {
    0
  } else {
    level_data.bit_to_level[@base.msb(left ^ right)]
  }
}

///|
fn child_index(
  level_data : LevelData,
  level : @base.LevelID,
  cell : @base.CellID,
) -> Int32 {
  guard level > 1 else { abort("child level index out of bounds") }
  let offset = level_data.lidx_to_children_offsets[level_id_to_index(level)]
  offset.reinterpret_as_int() + cell.reinterpret_as_int()
}

///|
/// Store the supplied view handles over their existing buffers.
pub fn MultiLevelPartitionView::new(
  level_data : LevelDataPtr,
  partition : @base.VectorView[@base.PartitionID],
  cell_to_children : @base.VectorView[@base.CellID],
) -> MultiLevelPartitionView {
  { level_data, partition, cell_to_children, }
}

///|
pub fn MultiLevelPartitionView::empty() -> MultiLevelPartitionView {
  MultiLevelPartitionView::new(
    None,
    @base.VectorView::new([]),
    @base.VectorView::new([]),
  )
}

///|
pub fn MultiLevelPartitionView::get_cell(
  self : MultiLevelPartitionView,
  level : @base.LevelID,
  node : @base.NodeID,
) -> @base.CellID {
  get_cell_from(
    self.level_data.unwrap(),
    self.partition[node.reinterpret_as_int()],
    level,
  )
}

///|
pub fn MultiLevelPartitionView::get_query_level(
  self : MultiLevelPartitionView,
  start : @base.NodeID,
  target : @base.NodeID,
  node : @base.NodeID,
) -> @base.LevelID {
  let level_data = self.level_data.unwrap()
  let start_partition = self.partition[start.reinterpret_as_int()]
  let target_partition = self.partition[target.reinterpret_as_int()]
  let node_partition = self.partition[node.reinterpret_as_int()]
  highest_different_level(level_data, start_partition, node_partition).min(
    highest_different_level(level_data, target_partition, node_partition),
  )
}

///|
pub fn MultiLevelPartitionView::get_partition_id(
  self : MultiLevelPartitionView,
  node : @base.NodeID,
) -> @base.PartitionID {
  self.partition[node.reinterpret_as_int()]
}

///|
pub fn MultiLevelPartitionView::get_query_level_from_partition_ids(
  self : MultiLevelPartitionView,
  start : @base.PartitionID,
  target : @base.PartitionID,
  node : @base.PartitionID,
) -> @base.LevelID {
  let level_data = self.level_data.unwrap()
  highest_different_level(level_data, start, node).min(
    highest_different_level(level_data, target, node),
  )
}

///|
pub fn MultiLevelPartitionView::get_highest_different_level_from_partition_ids(
  self : MultiLevelPartitionView,
  first : @base.PartitionID,
  second : @base.PartitionID,
) -> @base.LevelID {
  highest_different_level(self.level_data.unwrap(), first, second)
}

///|
pub fn MultiLevelPartitionView::get_highest_different_level(
  self : MultiLevelPartitionView,
  first : @base.NodeID,
  second : @base.NodeID,
) -> @base.LevelID {
  let left = self.partition[first.reinterpret_as_int()]
  let right = self.partition[second.reinterpret_as_int()]
  highest_different_level(self.level_data.unwrap(), left, right)
}

///|
pub fn MultiLevelPartitionView::get_number_of_levels(
  self : MultiLevelPartitionView,
) -> Byte {
  self.level_data.unwrap().num_level.to_byte()
}

///|
pub fn MultiLevelPartitionView::get_number_of_cells(
  self : MultiLevelPartitionView,
  level : @base.LevelID,
) -> UInt32 {
  self.get_cell(level, (self.partition.size() - 1).reinterpret_as_uint())
}

///|
pub fn MultiLevelPartitionView::begin_children(
  self : MultiLevelPartitionView,
  level : @base.LevelID,
  cell : @base.CellID,
) -> UInt32 {
  self.cell_to_children[child_index(self.level_data.unwrap(), level, cell)]
}

///|
pub fn MultiLevelPartitionView::end_children(
  self : MultiLevelPartitionView,
  level : @base.LevelID,
  cell : @base.CellID,
) -> UInt32 {
  self.cell_to_children[child_index(self.level_data.unwrap(), level, cell) + 1]
}

///|
pub impl PartitionStorage for MultiLevelPartitionView with fn level_data(self) {
  self.level_data
}

///|
pub impl PartitionStorage for MultiLevelPartitionView with fn partition(self) {
  self.partition.data()
}

///|
pub impl PartitionStorage for MultiLevelPartitionView with fn children(self) {
  self.cell_to_children.data()
}

///|
pub impl PartitionStorage for MultiLevelPartitionView with fn load(
  self,
  level_data,
  partition,
  children,
) {
  guard self.level_data is Some(target) else {
    raise @base.exception("partition view has no level data")
  }
  guard partition.length() <= self.partition.size() &&
    children.length() <= self.cell_to_children.size() else {
    raise @base.exception("Trying to resize a view to a larger size.")
  }
  target.num_level = level_data.num_level
  target.lidx_to_offset = level_data.lidx_to_offset
  target.lidx_to_mask = level_data.lidx_to_mask
  target.bit_to_level = level_data.bit_to_level
  target.lidx_to_children_offsets = level_data.lidx_to_children_offsets
  self.partition.resize(partition.length())
  self.cell_to_children.resize(children.length())
  for index, value in partition {
    self.partition[index] = value
  }
  for index, value in children {
    self.cell_to_children[index] = value
  }
}

///|
// The archive stores the fixed-width level data with 64-bit alignment.
const LEVEL_DATA_SIZE = 272

///|
const LEVEL_OFFSETS_START = 4

///|
const LEVEL_MASKS_START = 24

///|
const LEVEL_BITS_START = 144

///|
const LEVEL_CHILD_OFFSETS_START = 208

///|
fn encode_level_data(data : LevelData) -> Bytes raise @base.Exception {
  let packed_levels = MAX_PARTITION_LEVELS - 1
  guard data.lidx_to_offset.length() == packed_levels &&
    data.lidx_to_mask.length() == packed_levels &&
    data.bit_to_level.length() == PARTITION_BITS &&
    data.lidx_to_children_offsets.length() == packed_levels else {
    raise @base.exception("invalid partition level data dimensions")
  }
  let bytes = FixedArray::make(LEVEL_DATA_SIZE, b'\x00')
  bytes.unsafe_write_uint32_le(0, data.num_level)
  for index in 0..<packed_levels {
    bytes[LEVEL_OFFSETS_START + index] = data.lidx_to_offset[index]
    bytes.unsafe_write_uint64_le(
      LEVEL_MASKS_START + 8 * index,
      data.lidx_to_mask[index],
    )
    bytes.unsafe_write_uint32_le(
      LEVEL_CHILD_OFFSETS_START + 4 * index,
      data.lidx_to_children_offsets[index],
    )
  }
  for index, level in data.bit_to_level {
    bytes[LEVEL_BITS_START + index] = level
  }
  Bytes::from_array(bytes[:])
}

///|
fn decode_level_data(bytes : Bytes) -> LevelData raise @base.Exception {
  guard bytes.length() == LEVEL_DATA_SIZE else {
    raise @base.exception("invalid partition level data size")
  }
  let packed_levels = MAX_PARTITION_LEVELS - 1
  {
    num_level: bytes.unsafe_read_uint32_le(0),
    lidx_to_offset: Array::makei(packed_levels, i => {
      bytes[LEVEL_OFFSETS_START + i]
    }),
    lidx_to_mask: Array::makei(packed_levels, i => {
      bytes.unsafe_read_uint64_le(LEVEL_MASKS_START + 8 * i)
    }),
    bit_to_level: Array::makei(PARTITION_BITS, i => bytes[LEVEL_BITS_START + i]),
    lidx_to_children_offsets: Array::makei(packed_levels, i => {
      bytes.unsafe_read_uint32_le(LEVEL_CHILD_OFFSETS_START + 4 * i)
    }),
  }
}

///|
fn[A : @io.Bytewise] read_partition_vector(
  reader : @io.TarFileReader,
  name : String,
) -> Array[A] raise {
  let count = reader.read_element_count64(name)
  guard count <= 2147483647UL else {
    raise @base.exception("partition vector exceeds array capacity")
  }
  reader.read_into(name, count=count.to_int())
}

///|
pub fn[T : PartitionerSerialization] read(
  reader : @io.TarFileReader,
  name : String,
  value : T,
) -> Unit raise {
  value.read_archive(reader, name)
}

///|
pub fn[T : PartitionerSerialization] write(
  writer : @io.TarFileWriter,
  name : String,
  value : T,
) -> Unit raise {
  value.write_archive(writer, name)
}

///|
pub impl PartitionerSerialization for MultiLevelPartitionImpl with fn read_archive(
  self,
  reader,
  name,
) {
  let level_data = decode_level_data(
    reader.read_entry_bytes(name + "/level_data"),
  )
  let partition : Array[@base.PartitionID] = read_partition_vector(
    reader,
    name + "/partition",
  )
  let children : Array[@base.CellID] = read_partition_vector(
    reader,
    name + "/cell_to_children",
  )
  PartitionStorage::load(self, level_data, partition, children)
}

///|
pub impl PartitionerSerialization for MultiLevelPartitionView with fn read_archive(
  self,
  reader,
  name,
) {
  let level_data = decode_level_data(
    reader.read_entry_bytes(name + "/level_data"),
  )
  let partition : Array[@base.PartitionID] = read_partition_vector(
    reader,
    name + "/partition",
  )
  let children : Array[@base.CellID] = read_partition_vector(
    reader,
    name + "/cell_to_children",
  )
  PartitionStorage::load(self, level_data, partition, children)
}

///|
pub impl PartitionerSerialization for MultiLevelPartitionImpl with fn write_archive(
  self,
  writer,
  name,
) {
  guard PartitionStorage::level_data(self) is Some(level_data) else {
    raise @base.exception("partition view has no level data")
  }
  let level_bytes = encode_level_data(level_data)
  let partition = PartitionStorage::partition(self)
  let children = PartitionStorage::children(self)
  writer.write_element_count64(name + "/level_data", 1UL)
  writer.write_bytes_entry(name + "/level_data", level_bytes)
  writer.write_element_count64(
    name + "/partition",
    partition.length().to_uint64(),
  )
  writer.write_from(name + "/partition", partition)
  writer.write_element_count64(
    name + "/cell_to_children",
    children.length().to_uint64(),
  )
  writer.write_from(name + "/cell_to_children", children)
}

///|
pub impl PartitionerSerialization for MultiLevelPartitionView with fn write_archive(
  self,
  writer,
  name,
) {
  guard PartitionStorage::level_data(self) is Some(level_data) else {
    raise @base.exception("partition view has no level data")
  }
  let level_bytes = encode_level_data(level_data)
  let partition = PartitionStorage::partition(self)
  let children = PartitionStorage::children(self)
  writer.write_element_count64(name + "/level_data", 1UL)
  writer.write_bytes_entry(name + "/level_data", level_bytes)
  writer.write_element_count64(
    name + "/partition",
    partition.length().to_uint64(),
  )
  writer.write_from(name + "/partition", partition)
  writer.write_element_count64(
    name + "/cell_to_children",
    children.length().to_uint64(),
  )
  writer.write_from(name + "/cell_to_children", children)
}
