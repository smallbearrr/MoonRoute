// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/range_table.hpp

///|
pub type BlockT = Array[Byte]

///|
pub type BlockContainerT = Array[BlockT]

///|
pub type OffsetContainerT = Array[UInt32]

///|
pub struct RangeT {
  priv first : UInt32
  priv last : UInt32
}

///|
pub fn RangeT::front(self : RangeT) -> UInt32 {
  self.first
}

///|
pub fn RangeT::back(self : RangeT) -> UInt32 {
  self.last - 1U
}

///|
pub fn RangeT::size(self : RangeT) -> UInt32 {
  self.last - self.first
}

///|
pub fn RangeT::iter(self : RangeT) -> Iter[UInt32] {
  let mut current = self.first
  Iter::new(() => {
    if current < self.last {
      let value = current
      current += 1U
      Some(value)
    } else {
      None
    }
  })
}

///|
pub struct RangeTable {
  block_size : Int32
  block_offsets : OffsetContainerT
  diff_blocks : BlockContainerT
  sum_lengths : UInt32
}

///|
pub fn RangeTable::default(
  block_size~ : Int32 = 16,
) -> RangeTable raise @base.Exception {
  if block_size < 0 || block_size == 2147483647 {
    raise @base.exception("invalid range table block size")
  }
  RangeTable::new_encoded(block_size~, [], [], 0U)
}

///|
pub fn RangeTable::new(
  lengths : ArrayView[UInt32],
  block_size~ : Int32 = 16,
) -> RangeTable raise @base.Exception {
  if block_size < 0 || block_size == 2147483647 {
    raise @base.exception("invalid range table block size")
  }
  let blocks : Array[Array[Byte]] = []
  let offsets : Array[UInt32] = []
  let mut last_length = 0U
  let mut prefix_sum = 0U
  let mut block_index = 0
  let mut block : Array[Byte] = Array::make(block_size, 0)
  for length in lengths {
    if length > 255U {
      raise @base.exception("range length exceeds 255 bytes")
    }
    if block_index == 0 {
      offsets.push(prefix_sum)
    } else {
      block[block_index - 1] = last_length.to_byte()
    }
    if block_index == block_size {
      blocks.push(block)
      block = Array::make(block_size, 0)
    }
    prefix_sum += length
    last_length = length
    block_index = (block_index + 1) % (block_size + 1)
  }
  if block_index == 0 {
    offsets.push(prefix_sum)
    block_index = if block_size == 0 { 0 } else { 1 }
    last_length = 0U
  }
  while block_index != 0 {
    block[block_index - 1] = last_length.to_byte()
    last_length = 0U
    block_index = (block_index + 1) % (block_size + 1)
  }
  blocks.push(block)
  {
    block_size,
    block_offsets: offsets,
    diff_blocks: blocks,
    sum_lengths: prefix_sum,
  }
}

///|
/// Shares the supplied encoded offsets and differential blocks.
pub fn RangeTable::new_encoded(
  block_size~ : Int32,
  block_offsets : OffsetContainerT,
  diff_blocks : BlockContainerT,
  sum_lengths : UInt32,
) -> RangeTable {
  { block_size, block_offsets, diff_blocks, sum_lengths, }
}

///|
pub fn RangeTable::block_size(self : RangeTable) -> Int32 {
  self.block_size
}

///|
pub fn RangeTable::write(
  self : RangeTable,
  writer : ArchiveWriter,
  name : String,
) -> Unit raise {
  (writer.write_words32)(name + "/sum_lengths.meta", [self.sum_lengths])
  writer.write_element_count(
    name + "/block_offsets",
    self.block_offsets.length(),
  )
  (writer.write_words32)(name + "/block_offsets", self.block_offsets)
  writer.write_element_count(name + "/diff_blocks", self.diff_blocks.length())
  let bytes : Array[Byte] = []
  for block in self.diff_blocks {
    bytes.append(block)
  }
  (writer.write_bytes)(name + "/diff_blocks", Bytes::from_array(bytes))
}

///|
pub fn RangeTable::read(
  reader : ArchiveReader,
  name : String,
  block_size~ : Int32 = 16,
) -> RangeTable raise {
  let sum_lengths = (reader.read_words32)(name + "/sum_lengths.meta", 1)[0]
  let offset_count = reader.read_element_count(name + "/block_offsets")
  let block_count = reader.read_element_count(name + "/diff_blocks")
  if block_size < 0 || block_size == 2147483647 || offset_count != block_count {
    raise @base.exception("invalid range table block metadata")
  }
  let block_offsets = (reader.read_words32)(
    name + "/block_offsets",
    offset_count,
  )
  let block_stride = block_size
  let byte_count = checked_tar_count(
    block_count.to_uint64() * block_stride.to_uint64(),
  )
  let data = reader.read_sized_bytes(name + "/diff_blocks", byte_count)
  let blocks : Array[BlockT] = []
  for index in 0..<block_count {
    let offset = index * block_stride
    blocks.push(data[offset:offset + block_size].to_owned())
  }
  RangeTable::new_encoded(block_size~, block_offsets, blocks, sum_lengths)
}

///|
pub fn RangeTable::get_range(self : RangeTable, id : UInt32) -> RangeT {
  let group_size = (self.block_size + 1).reinterpret_as_uint()
  let internal_index = (id % group_size).reinterpret_as_int()
  let block_index = id / group_size
  if block_index >= self.block_offsets.length().reinterpret_as_uint() ||
    block_index >= self.diff_blocks.length().reinterpret_as_uint() {
    abort("range table index out of range")
  }
  let block_index = block_index.reinterpret_as_int()
  let mut begin_index = self.block_offsets[block_index]
  let block = self.diff_blocks[block_index]
  for index in 0..<internal_index {
    begin_index += block[index].to_uint()
  }
  let end_index = if internal_index < self.block_size {
    begin_index + block[internal_index].to_uint()
  } else {
    self.block_offsets[block_index + 1]
  }
  if begin_index > end_index || end_index > self.sum_lengths {
    abort("range table offsets out of range")
  }
  { first: begin_index, last: end_index, }
}
