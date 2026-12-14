// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/serialization.hpp

///|
pub fn pack_bits(
  data : ArrayView[Bool],
  base_index : Int32,
  count : Int32,
) -> UInt64 raise {
  if count < 0 || count > 64 {
    raise @base.exception("packed bit count exceeds block width")
  }
  pack_bool_block(base_index, count, index => data[index])
}

///|
fn pack_bool_block(
  base_index : Int32,
  count : Int32,
  get : (Int32) -> Bool,
) -> UInt64 {
  let mut value = 0UL
  for bit in 0..<count {
    if get(base_index + bit) {
      value = value | (1UL << bit)
    }
  }
  value
}

///|
pub fn unpack_bits(
  data : Array[Bool],
  base_index : Int32,
  count : Int32,
  value : UInt64,
) -> Unit raise {
  if count < 0 || count > 64 {
    raise @base.exception("packed bit count exceeds block width")
  }
  unpack_bool_block(base_index, count, value, (index, bit) => data[index] = bit)
}

///|
fn unpack_bool_block(
  base_index : Int32,
  count : Int32,
  value : UInt64,
  set : (Int32, Bool) -> Unit,
) -> Unit {
  for bit in 0..<count {
    set(base_index + bit, (value & (1UL << bit)) != 0UL)
  }
}

///|
pub fn[T : Bytewise] write_buffer_array(
  writer : BufferWriter,
  values : Array[T],
) -> Unit {
  writer.write_element_count64(values.length().to_uint64())
  for value in values {
    writer.write_from(value)
  }
}

///|
pub fn[T : Bytewise] read_buffer_array(
  reader : BufferReader,
  values : Array[T],
) -> Unit raise {
  let count = reader.read_element_count64()
  if count > 2147483647UL {
    raise @base.exception("vector exceeds array capacity")
  }
  values.clear()
  for _ in 0..<count.to_int() {
    values.push(reader.read_into())
  }
}

///|
pub fn write_buffer_bytes(writer : BufferWriter, value : Bytes) -> Unit {
  writer.write_element_count64(value.length().to_uint64())
  writer.write_from(value.to_array())
}

///|
pub fn read_buffer_bytes(reader : BufferReader) -> Bytes raise {
  let length = reader.read_element_count64()
  if length > 2147483647UL {
    raise @base.exception("string exceeds byte array capacity")
  }
  let bytes : Array[Byte] = reader.read_into(width=length.to_int())
  Bytes::from_array(bytes[:])
}

///|
pub fn write_buffer_string(writer : BufferWriter, value : String) -> Unit {
  write_buffer_bytes(writer, @utf8.encode(value))
}

///|
pub fn read_buffer_string(reader : BufferReader) -> String raise {
  decode_serialized_string(read_buffer_bytes(reader))
}

///|
fn decode_serialized_string(bytes : Bytes) -> String raise {
  @utf8.decode(bytes) catch {
    _ => raise @base.exception("invalid string encoding")
  }
}

///|
pub fn[K, V] write_buffer_map(
  writer : BufferWriter,
  values : @sorted_map.SortedMap[K, V],
  write_key~ : (BufferWriter, K) -> Unit raise?,
  write_value~ : (BufferWriter, V) -> Unit raise?,
) -> Unit raise? {
  writer.write_element_count64(values.length().to_uint64())
  for key, value in values.iter2() {
    write_key(writer, key)
    write_value(writer, value)
  }
}

///|
pub fn[K : Compare, V] read_buffer_map(
  reader : BufferReader,
  values : @sorted_map.SortedMap[K, V],
  read_key~ : (BufferReader) -> K raise,
  read_value~ : (BufferReader) -> V raise,
) -> Unit raise {
  let count = reader.read_element_count64()
  for index = 0UL; index < count; index = index + 1UL {
    let key = read_key(reader)
    let value = read_value(reader)
    if !values.contains(key) {
      values[key] = value
    }
  }
}

///|
/// Writes the layout's ordered block table to the buffer.
pub fn write(writer : BufferWriter, layout : &BaseDataLayout) -> Unit {
  let blocks = layout.blocks()
  writer.write_element_count64(blocks.length().to_uint64())
  for name, block in blocks.iter2() {
    write_buffer_string(writer, name.0)
    writer.write_from(block.num_entries)
    writer.write_from(block.byte_size)
    writer.write_from(block.offset)
  }
}

///|
/// Reads the block table into the layout, preserving existing entries.
pub fn read(reader : BufferReader, layout : &BaseDataLayout) -> Unit raise {
  let count = reader.read_element_count64()
  for index = 0UL; index < count; index = index + 1UL {
    let length = reader.read_element_count64()
    if length > 2147483647UL {
      raise @base.exception("layout block name exceeds buffer capacity")
    }
    let bytes : Array[Byte] = reader.read_into(width=length.to_int())
    let name = @utf8.decode(Bytes::from_array(bytes[:])) catch {
      _ => raise @base.exception("invalid block name encoding")
    }
    let block = Block::new(
      reader.read_into(),
      reader.read_into(),
      reader.read_into(),
    )
    if !layout.has_block(name) {
      layout.set_block(name, block)
    }
  }
}

///|
pub fn write_tar_bytes(
  writer : TarFileWriter,
  name : String,
  value : Bytes,
) -> Unit raise {
  writer.write_element_count64(name, value.length().to_uint64())
  writer.write_bytes_entry(name, value)
}

///|
pub fn read_tar_bytes(reader : TarFileReader, name : String) -> Bytes raise {
  let count = reader.read_element_count64(name)
  if count > 2147483647UL {
    raise @base.exception("string exceeds byte array capacity")
  }
  check_serialized_entry_size(reader, name, count.to_int64())
  reader.read_entry_bytes(name)
}

///|
pub fn write_tar_string(
  writer : TarFileWriter,
  name : String,
  value : String,
) -> Unit raise {
  write_tar_bytes(writer, name, @utf8.encode(value))
}

///|
pub fn read_tar_string(reader : TarFileReader, name : String) -> String raise {
  decode_serialized_string(read_tar_bytes(reader, name))
}

///|
fn check_serialized_entry_size(
  reader : TarFileReader,
  name : String,
  expected_size : Int64,
) -> Unit raise {
  if reader.find(name).size != expected_size {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      name + ": Datatype size does not match file size.",
    )
  }
}

///|
pub fn[T : Bytewise] write_tar_array(
  writer : TarFileWriter,
  name : String,
  values : Array[T],
) -> Unit raise {
  writer.write_element_count64(name, values.length().to_uint64())
  writer.write_from(name, values)
}

///|
pub fn[T : Bytewise] read_tar_array(
  reader : TarFileReader,
  name : String,
  values : Array[T],
) -> Unit raise {
  let count = reader.read_element_count64(name)
  if count > 2147483647UL {
    raise @base.exception("vector exceeds array capacity")
  }
  values.clear()
  let result : Array[T] = reader.read_into(name, count=count.to_int())
  for value in result {
    values.push(value)
  }
}

///|
pub fn[T : Bytewise] write_tar_vector_view(
  writer : TarFileWriter,
  name : String,
  values : @base.VectorView[T],
) -> Unit raise {
  writer.write_element_count64(name, values.size().to_uint64())
  writer.write_from(name, values.data())
}

///|
pub fn[T : Bytewise] read_tar_vector_view(
  reader : TarFileReader,
  name : String,
  values : @base.VectorView[T],
) -> Unit raise {
  let count = reader.read_element_count64(name)
  if count > 2147483647UL {
    raise @base.exception("vector exceeds array capacity")
  }
  values.resize(count.to_int())
  let decoded : Array[T] = reader.read_into(name, count=values.size())
  for index, value in decoded {
    values[index] = value
  }
}

///|
pub fn[T : Bytewise] write_tar_deallocating_vector(
  writer : TarFileWriter,
  name : String,
  values : @ds.DeallocatingVector[T],
) -> Unit raise {
  writer.write_element_count64(name, values.size().to_uint64())
  let mut index = 0
  writer.write_streaming(name, values.size().to_uint64(), () => {
    let value = values[index]
    index = index + 1
    value
  })
}

///|
pub fn[T : Bytewise] write_deallocating_vector(
  writer : TarFileWriter,
  name : String,
  values : @ds.DeallocatingVector[T],
) -> Unit raise {
  write_tar_deallocating_vector(writer, name, values)
}

///|
pub fn[T : Bytewise] read_tar_deallocating_vector(
  reader : TarFileReader,
  name : String,
  values : @ds.DeallocatingVector[T],
) -> Unit raise {
  let count = reader.read_element_count64(name)
  if count > 2147483647UL {
    raise @base.exception("vector exceeds array capacity")
  }
  check_serialized_entry_size(
    reader,
    name,
    count.to_int64() * T::byte_width().to_int64(),
  )
  values.clear()
  reader.read_streaming(name, value => values.push_back(value))
}

///|
pub fn write_bool_vector(
  writer : TarFileWriter,
  name : String,
  values : ArrayView[Bool],
) -> Unit raise {
  write_packed_bools(writer, name, values.length(), index => values[index])
}

///|
pub fn write_packed_bool_vector_view(
  writer : TarFileWriter,
  name : String,
  values : @base.PackedBoolVectorView,
) -> Unit raise {
  write_packed_bools(writer, name, values.size(), index => values.at(index))
}

///|
fn packed_bool_block_count(count : Int32) -> UInt64 {
  (count.to_uint64() + 63UL) / 64UL
}

///|
fn write_packed_bools(
  writer : TarFileWriter,
  name : String,
  count : Int32,
  get : (Int32) -> Bool,
) -> Unit raise {
  writer.write_element_count64(name, count.to_uint64())
  let mut index = 0
  writer.write_streaming_encoded(name, packed_bool_block_count(count), 8, encoded => {
    let bit_count = (count - index).min(64)
    let packed = pack_bool_block(index, bit_count, get)
    index = index + bit_count
    encoded.write_uint64_le(packed)
  })
}

///|
pub fn read_bool_vector(
  reader : TarFileReader,
  name : String,
  values : Array[Bool],
) -> Unit raise {
  read_packed_bools(reader, name, length => values.resize(length, false), (
    index,
    bit,
  ) => values[index] = bit)
}

///|
pub fn read_packed_bool_vector_view(
  reader : TarFileReader,
  name : String,
  values : @base.PackedBoolVectorView,
) -> Unit raise {
  read_packed_bools(reader, name, length => values.resize(length), (index, bit) => {
    values[index] = bit
  })
}

///|
fn read_packed_bools(
  reader : TarFileReader,
  name : String,
  resize : (Int32) -> Unit raise,
  set : (Int32, Bool) -> Unit,
) -> Unit raise {
  let count = reader.read_element_count64(name)
  if count > 2147483647UL {
    raise @base.exception("vector exceeds array capacity")
  }
  let length = count.to_int()
  resize(length)
  check_serialized_entry_size(
    reader,
    name,
    (packed_bool_block_count(length) * 8UL).to_int64(),
  )
  let mut index = 0
  reader.read_streaming(name, (block : UInt64) => {
    let bit_count = (length - index).min(64)
    unpack_bool_block(index, bit_count, block, set)
    index = index + bit_count
  })
}
