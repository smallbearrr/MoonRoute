// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/indexed_data.hpp

///|
pub const BLOCK_SIZE : Int32 = 16

///|
pub(all) struct BlockReference {
  offset : UInt32
  descriptor : UInt32
}

///|
pub type BlocksNumberType = UInt32

///|
pub type DataSizeType = UInt64

///|
pub type ResultType = Bytes

///|
pub type ValueType = Byte

///|
pub struct VariableGroupBlock {
  block_size : Int32
}

///|
#valtype
pub(all) struct VariableGroupAdvance {
  data_offset : Int32
  length_offset : Int32
}

///|
pub fn VariableGroupBlock::new(block_size~ : Int32 = 16) -> VariableGroupBlock {
  { block_size, }
}

///|
pub fn VariableGroupBlock::block_size(self : VariableGroupBlock) -> Int32 {
  self.block_size
}

///|
pub fn VariableGroupBlock::log256(
  _self : VariableGroupBlock,
  value : UInt32,
) -> UInt32 {
  if value == 0U {
    0U
  } else if value < 0x100U {
    1U
  } else if value < 0x10000U {
    2U
  } else {
    3U
  }
}

///|
pub fn VariableGroupBlock::sum2bits(
  _self : VariableGroupBlock,
  input : UInt32,
) -> UInt32 {
  let value = ((input >> 2) & 0x33333333U) + (input & 0x33333333U)
  let value = ((value >> 4) & 0x0f0f0f0fU) + (value & 0x0f0f0f0fU)
  let value = ((value >> 8) & 0x00ff00ffU) + (value & 0x00ff00ffU)
  ((value >> 16) & 0x0000ffffU) + (value & 0x0000ffffU)
}

///|
pub fn VariableGroupBlock::var_advance(
  _self : VariableGroupBlock,
  data_offset : Int32,
  lengths : ArrayView[Byte],
  length_offset : Int32,
  byte_length : UInt32,
) -> VariableGroupAdvance {
  let mut data = data_offset
  let mut length = length_offset
  for shift in 0..<byte_length.to_int() {
    data += (lengths[length].to_int() & 0xff) << (shift * 8)
    length += 1
  }
  { data_offset: data, length_offset: length, }
}

///|
/// Encodes the lengths between the inclusive endpoint indices `first` and `last`.
pub fn VariableGroupBlock::write_block_prefix(
  self : VariableGroupBlock,
  offsets : ArrayView[UInt32],
  first : Int32,
  last : Int32,
) -> Array[Byte] raise @base.Exception {
  let prefix : Array[Byte] = []
  for index in first..<last {
    let length = offsets[index + 1] - offsets[index]
    if length >= 0x1000000U {
      raise @base.exception("too large data length \{length}")
    }
    let byte_length = self.log256(length).to_int()
    for byte_index in 0..<byte_length {
      prefix.push(((length >> (byte_index * 8)) & 0xffU).to_byte())
    }
  }
  prefix
}

///|
/// Returns the block reference and the byte offset following its prefix.
pub fn VariableGroupBlock::write_block_reference(
  self : VariableGroupBlock,
  offsets : ArrayView[UInt32],
  first : Int32,
  last : Int32,
  data_offset : DataSizeType,
) -> (BlockReference, DataSizeType) raise @base.Exception {
  if data_offset > 0xffffffffUL {
    raise @base.exception("indexed data block offset exceeds 32 bits")
  }
  let mut descriptor = 0U
  let mut prefix_length = 0UL
  for index = last - 1; index >= first; index = index - 1 {
    let length = offsets[index + 1] - offsets[index]
    if length >= 0x1000000U {
      raise @base.exception("too large data length \{length}")
    }
    let byte_length = self.log256(length)
    descriptor = (descriptor << 2) | byte_length
    prefix_length += byte_length.to_uint64()
  }
  ({ offset: data_offset.to_uint(), descriptor, }, data_offset + prefix_length)
}

///|
/// Returns absolute slice boundaries for the requested item.
pub fn VariableGroupBlock::read_refrenced_block(
  self : VariableGroupBlock,
  reference : BlockReference,
  local_index : UInt32,
  values : ArrayView[Byte],
  block_end : Int32,
) -> (Int32, Int32) {
  let prefix_length = self.sum2bits(reference.descriptor).to_int()
  let mut data_offset = reference.offset.to_int() + prefix_length
  let mut prefix_offset = reference.offset.to_int()
  for index in 0..<local_index.to_int() {
    let bytes = (reference.descriptor >> (index * 2)) & 0x3U
    let advanced = self.var_advance(data_offset, values, prefix_offset, bytes)
    data_offset = advanced.data_offset
    prefix_offset = advanced.length_offset
  }
  if local_index < self.block_size.to_uint() {
    let bytes = (reference.descriptor >> (local_index.to_int() * 2)) & 0x3U
    let advanced = self.var_advance(data_offset, values, prefix_offset, bytes)
    (data_offset, advanced.data_offset)
  } else {
    (data_offset, block_end)
  }
}

///|
pub struct FixedGroupBlock {
  block_size : Int32
}

///|
pub fn FixedGroupBlock::new(block_size~ : Int32 = 16) -> FixedGroupBlock {
  { block_size, }
}

///|
pub fn FixedGroupBlock::block_size(self : FixedGroupBlock) -> Int32 {
  self.block_size
}

///|
/// Encodes lengths between `first` and `last` and pads the prefix to the block size.
pub fn FixedGroupBlock::write_block_prefix(
  self : FixedGroupBlock,
  offsets : ArrayView[UInt32],
  first : Int32,
  last : Int32,
) -> Array[Byte] raise @base.Exception {
  let prefix = Array::make(self.block_size, 0UL.to_byte())
  for index in first..<last {
    let length = offsets[index + 1] - offsets[index]
    if length > 255U {
      raise @base.exception("too large data length \{length} > 255")
    }
    prefix[index - first] = length.to_byte()
  }
  prefix
}

///|
/// Returns the block reference and the byte offset following its prefix.
pub fn FixedGroupBlock::write_block_reference(
  self : FixedGroupBlock,
  data_offset : DataSizeType,
) -> (BlockReference, DataSizeType) raise @base.Exception {
  if data_offset > 0xffffffffUL {
    raise @base.exception("indexed data block offset exceeds 32 bits")
  }
  (
    { offset: data_offset.to_uint(), descriptor: 0U, },
    data_offset + self.block_size.to_uint64(),
  )
}

///|
/// Returns absolute slice boundaries for the requested item.
pub fn FixedGroupBlock::read_refrenced_block(
  self : FixedGroupBlock,
  reference : BlockReference,
  local_index : UInt32,
  values : ArrayView[Byte],
  block_end : Int32,
) -> (Int32, Int32) {
  let prefix_offset = reference.offset.reinterpret_as_int()
  let mut data_offset = prefix_offset + self.block_size
  for index in 0..<local_index.to_int() {
    data_offset += values[prefix_offset + index].to_uint().to_int()
  }
  if local_index < self.block_size.to_uint() {
    (
      data_offset,
      data_offset +
      values[prefix_offset + local_index.to_int()].to_uint().to_int(),
    )
  } else {
    (data_offset, block_end)
  }
}

///|
pub struct IndexedData {
  block_size : Int32
  variable : Bool
  blocks : Array[BlockReference]
  bytes : Array[Byte]
}

///|
pub fn IndexedData::default(
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> IndexedData raise @base.Exception {
  check_indexed_block_size(block_size, variable)
  { block_size, variable, blocks: [], bytes: [], }
}

///|
pub struct IndexedDataView {
  block_size : Int32
  variable : Bool
  blocks : @base.VectorView[BlockReference]
  bytes : @base.VectorView[Byte]
}

///|
pub fn IndexedDataView::default(
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> IndexedDataView raise @base.Exception {
  IndexedDataView::new([], [], block_size~, variable~)
}

///|
pub fn IndexedDataView::new(
  blocks : Array[BlockReference],
  values : Array[Byte],
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> IndexedDataView raise @base.Exception {
  IndexedDataView::from_views(
    @base.VectorView::new(blocks),
    @base.VectorView::new(values),
    block_size~,
    variable~,
  )
}

///|
/// Binds existing encoded storage. Edits to the referenced elements are visible.
pub fn IndexedDataView::from_views(
  blocks : @base.VectorView[BlockReference],
  values : @base.VectorView[Byte],
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> IndexedDataView raise @base.Exception {
  check_indexed_block_size(block_size, variable)
  { block_size, variable, blocks, bytes: values, }
}

///|
fn check_indexed_block_size(
  block_size : Int32,
  variable : Bool,
) -> Unit raise @base.Exception {
  if block_size < 0 || block_size == 2147483647 || (variable && block_size > 16) {
    raise @base.exception("invalid indexed data block size")
  }
}

///|
pub fn IndexedData::new(
  offsets : ArrayView[UInt32],
  data : ArrayView[Byte],
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> IndexedData raise @base.Exception {
  check_indexed_block_size(block_size, variable)
  for index, offset in offsets {
    if offset > data.length().reinterpret_as_uint() ||
      (index > 0 && offset < offsets[index - 1]) {
      raise @base.exception("invalid indexed data offset")
    }
  }
  let variable_policy = VariableGroupBlock::new(block_size~)
  let fixed_policy = FixedGroupBlock::new(block_size~)
  let blocks : Array[BlockReference] = []
  let values : Array[Byte] = []
  let item_count = offsets.length() - 1
  let group_size = block_size + 1
  let mut first = 0
  while first < item_count {
    let last = first + group_size.min(item_count - first)
    let stored_lengths_end = first + block_size.min(item_count - first)
    let data_offset = values.length().to_uint64()
    if variable {
      let (reference, _) = variable_policy.write_block_reference(
        offsets, first, stored_lengths_end, data_offset,
      )
      blocks.push(reference)
      values.append(
        variable_policy.write_block_prefix(offsets, first, stored_lengths_end),
      )
    } else {
      let (reference, _) = fixed_policy.write_block_reference(data_offset)
      blocks.push(reference)
      values.append(
        fixed_policy.write_block_prefix(offsets, first, stored_lengths_end),
      )
    }
    let data_start = offsets[first].reinterpret_as_int()
    let data_end = offsets[last].reinterpret_as_int()
    values.append(data[data_start:data_end])
    first = last
  }
  { block_size, variable, blocks, bytes: values, }
}

///|
pub fn IndexedData::empty(self : IndexedData) -> Bool {
  self.blocks.length() == 0
}

///|
pub fn IndexedData::block_size(self : IndexedData) -> Int32 {
  self.block_size
}

///|
pub fn IndexedData::at(self : IndexedData, index : UInt32) -> Bytes {
  Bytes::from_array(self.at_view(index))
}

///|
/// Borrows the requested item's bytes from the encoded storage.
pub fn IndexedData::at_view(
  self : IndexedData,
  index : UInt32,
) -> ArrayView[Byte] {
  indexed_data_at_view(
    self.block_size,
    self.variable,
    self.blocks,
    self.bytes,
    index,
  )
}

///|
pub fn IndexedData::view(self : IndexedData) -> IndexedDataView {
  {
    block_size: self.block_size,
    variable: self.variable,
    blocks: @base.VectorView::new(self.blocks),
    bytes: @base.VectorView::new(self.bytes),
  }
}

///|
pub fn IndexedData::write(
  self : IndexedData,
  writer : ArchiveWriter,
  name : String,
) -> Unit raise {
  self.view().write(writer, name)
}

///|
pub fn IndexedData::read(
  reader : ArchiveReader,
  name : String,
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> IndexedData raise {
  check_indexed_block_size(block_size, variable)
  let block_count = reader.read_element_count(name + "/blocks")
  let blocks : Array[BlockReference] = if variable {
    let encoded = (reader.read_words64)(name + "/blocks", block_count)
    encoded.map(word => {
      offset: word.to_uint(),
      descriptor: (word >> 32).to_uint(),
    })
  } else {
    let offsets = (reader.read_words32)(name + "/blocks", block_count)
    offsets.map(offset => { offset, descriptor: 0U, })
  }
  let value_count = reader.read_element_count(name + "/values")
  let values = reader.read_sized_bytes(name + "/values", value_count)
  { block_size, variable, blocks, bytes: values, }
}

///|
pub fn IndexedDataView::read(
  reader : ArchiveReader,
  name : String,
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> IndexedDataView raise {
  IndexedData::read(reader, name, block_size~, variable~).view()
}

///|
pub fn IndexedDataView::write(
  self : IndexedDataView,
  writer : ArchiveWriter,
  name : String,
) -> Unit raise {
  let blocks = self.blocks.data()
  let bytes = self.bytes.data()
  writer.write_element_count(name + "/blocks", blocks.length())
  if self.variable {
    let encoded_blocks = blocks.map(block => {
      block.offset.to_uint64() | (block.descriptor.to_uint64() << 32)
    })
    (writer.write_words64)(name + "/blocks", encoded_blocks)
  } else {
    (writer.write_words32)(name + "/blocks", blocks.map(block => block.offset))
  }
  writer.write_element_count(name + "/values", bytes.length())
  (writer.write_bytes)(name + "/values", Bytes::from_array(bytes))
}

///|
pub fn IndexedDataView::empty(self : IndexedDataView) -> Bool {
  self.blocks.empty()
}

///|
pub fn IndexedDataView::block_size(self : IndexedDataView) -> Int32 {
  self.block_size
}

///|
pub fn IndexedDataView::at(self : IndexedDataView, index : UInt32) -> Bytes {
  Bytes::from_array(self.at_view(index))
}

///|
pub fn IndexedDataView::at_view(
  self : IndexedDataView,
  index : UInt32,
) -> ArrayView[Byte] {
  indexed_data_at_view(
    self.block_size,
    self.variable,
    self.blocks.data(),
    self.bytes.data(),
    index,
  )
}

///|
fn indexed_data_at_view(
  block_size : Int32,
  variable : Bool,
  blocks : ArrayView[BlockReference],
  values : ArrayView[Byte],
  index : UInt32,
) -> ArrayView[Byte] {
  let group_size = block_size + 1
  let group_size = group_size.reinterpret_as_uint()
  let block_index = index / group_size
  if values.length() == 0 ||
    block_index >= blocks.length().reinterpret_as_uint() {
    values[0:0]
  } else {
    let block_index = block_index.reinterpret_as_int()
    let reference = blocks[block_index]
    let block_end = if block_index + 1 < blocks.length() {
      blocks[block_index + 1].offset.to_int()
    } else {
      values.length()
    }
    let local_index = index % group_size
    let (first, last) = if variable {
      VariableGroupBlock::new(block_size~).read_refrenced_block(
        reference, local_index, values, block_end,
      )
    } else {
      FixedGroupBlock::new(block_size~).read_refrenced_block(
        reference, local_index, values, block_end,
      )
    }
    values[first:last]
  }
}
