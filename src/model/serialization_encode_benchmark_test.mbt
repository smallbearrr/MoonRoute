// MoonRoute infrastructure, no OSRM source.

///|
fn decode_edge_with_record_buffer(
  bytes : BytesView,
) -> @model.EdgeBasedEdge raise {
  let reader = @io.BufferReader::new(bytes.to_owned())
  let source : UInt32 = reader.read_into()
  let target : UInt32 = reader.read_into()
  let turn_id : UInt32 = reader.read_into()
  let weight : Int32 = reader.read_into()
  let distance : Float = reader.read_into()
  let packed : UInt32 = reader.read_into()
  @model.EdgeBasedEdge::with_data(
    source,
    target,
    @model.EdgeData::with_values(
      turn_id,
      @base.to_alias(weight),
      @base.to_alias(distance),
      @base.to_alias((packed & 0x3fffffffU).reinterpret_as_int()),
      (packed & (1U << 30)) != 0U,
      (packed & (1U << 31)) != 0U,
    ),
  )
}

///|
test "one million edge records write and read benchmark" {
  let count = 1000000
  let record = @model.EdgeBasedEdge::with_values(
    17U,
    31U,
    43U,
    @base.to_alias(-59),
    @base.to_alias(-67),
    @base.to_alias(61.5F),
    true,
    false,
  )
  let record_width = 24
  let old_writer = @buffer.Buffer()
  let old_write_start = @bench.monotonic_clock_start()
  for _ in 0..<count {
    old_writer.write_bytesview(@io.Bytewise::to_bytes(record)[:])
  }
  let old_write_us = @bench.monotonic_clock_end(old_write_start)
  let old_bytes = old_writer.to_bytes()

  let new_writer = @buffer.Buffer()
  let new_write_start = @bench.monotonic_clock_start()
  for _ in 0..<count {
    @io.Bytewise::encode(record, new_writer, None)
  }
  let new_write_us = @bench.monotonic_clock_end(new_write_start)
  let new_bytes = new_writer.to_bytes()
  assert_eq(new_bytes, old_bytes)

  let mut old_checksum = 0U
  let old_read_start = @bench.monotonic_clock_start()
  for index in 0..<count {
    let start = index * record_width
    let decoded = decode_edge_with_record_buffer(
      old_bytes[start:start + record_width],
    )
    old_checksum += decoded.target
  }
  let old_read_us = @bench.monotonic_clock_end(old_read_start)

  let mut new_checksum = 0U
  let new_read_start = @bench.monotonic_clock_start()
  for index in 0..<count {
    let start = index * record_width
    let decoded : @model.EdgeBasedEdge = @io.Bytewise::from_bytes(
      new_bytes[start:start + record_width],
    )
    new_checksum += decoded.target
  }
  let new_read_us = @bench.monotonic_clock_end(new_read_start)
  assert_eq(new_checksum, old_checksum)
  println(
    "edge record 1M, old write/read " +
    old_write_us.to_string() +
    "/" +
    old_read_us.to_string() +
    " us, direct write/read " +
    new_write_us.to_string() +
    "/" +
    new_read_us.to_string() +
    " us",
  )
}
