// MoonRoute infrastructure, no OSRM source.

///|
fn @buffer.Buffer::write_snapshot_string(self : Self, value : String) -> Unit {
  let bytes = @utf8.encode(value)
  self.write_int_le(bytes.length())
  self.write_bytesview(bytes[:])
}

///|
fn @buffer.Buffer::write_snapshot_tags(self : Self, tags : TagList) -> Unit {
  self.write_int_le(tags.size())
  for tag in tags.iter() {
    self.write_snapshot_string(tag.key)
    self.write_snapshot_string(tag.value)
  }
}

///|
fn write_snapshot_metadata(
  writer : @buffer.Buffer,
  version : UInt32,
  visible : Bool,
  timestamp : Int64,
  uid : Int32,
  changeset : Int64,
  user : String,
  tags : TagList,
) -> Unit {
  writer.write_int_le(version.reinterpret_as_int())
  writer.write_byte(if visible { 1 } else { 0 })
  writer.write_int64_le(timestamp)
  writer.write_int_le(uid)
  writer.write_int64_le(changeset)
  writer.write_snapshot_string(user)
  writer.write_snapshot_tags(tags)
}

///|
fn summarize_pbf_buffer(buffer : Buffer) -> Bytes {
  let writer = @buffer.Buffer()
  writer.write_int_le(buffer.len())
  for item in buffer.iter() {
    match item {
      Node(node) => {
        writer.write_byte(0)
        writer.write_int64_le(node.id)
        write_snapshot_metadata(
          writer,
          node.version,
          node.visible,
          node.timestamp,
          node.uid,
          node.changeset,
          node.user,
          node.tags,
        )
        writer.write_int_le(node.location.x)
        writer.write_int_le(node.location.y)
      }
      Way(way) => {
        writer.write_byte(1)
        writer.write_int64_le(way.id)
        write_snapshot_metadata(
          writer,
          way.version,
          way.visible,
          way.timestamp,
          way.uid,
          way.changeset,
          way.user,
          way.tags,
        )
        writer.write_int_le(way.nodes.length())
        for node in way.nodes {
          writer.write_int64_le(node.ref)
          writer.write_int_le(node.location.x)
          writer.write_int_le(node.location.y)
        }
      }
      Relation(relation) => {
        writer.write_byte(2)
        writer.write_int64_le(relation.id)
        write_snapshot_metadata(
          writer,
          relation.version,
          relation.visible,
          relation.timestamp,
          relation.uid,
          relation.changeset,
          relation.user,
          relation.tags,
        )
        writer.write_int_le(relation.members.length())
        for member in relation.members {
          writer.write_int64_le(member.ref)
          writer.write_byte(
            match member.member_type {
              Node => 0
              Way => 1
              Relation => 2
              _ => 3
            },
          )
          writer.write_snapshot_string(member.role)
        }
      }
      Area(area) => {
        writer.write_byte(3)
        writer.write_int64_le(area.id)
        write_snapshot_metadata(
          writer,
          area.version,
          area.visible,
          area.timestamp,
          area.uid,
          area.changeset,
          area.user,
          area.tags,
        )
        writer.write_int_le(area.rings.length())
        for ring in area.rings {
          writer.write_int_le(ring.outer.length())
          for node in ring.outer {
            writer.write_int64_le(node.ref)
            writer.write_int_le(node.location.x)
            writer.write_int_le(node.location.y)
          }
          writer.write_int_le(ring.inners.length())
          for inner in ring.inners {
            writer.write_int_le(inner.length())
            for node in inner {
              writer.write_int64_le(node.ref)
              writer.write_int_le(node.location.x)
              writer.write_int_le(node.location.y)
            }
          }
        }
      }
    }
  }
  writer.to_bytes()
}

///|
fn pbf_buffer_summaries(data : Bytes) -> Array[Bytes] raise {
  let reader = @osmium.Reader::new(
    @osmium.BytesSource::new(data),
    read_meta=false,
  )
  let summaries = []
  while reader.read() is Some(buffer) {
    summaries.push(summarize_pbf_buffer(buffer))
  }
  summaries
}

///|
fn pbf_data_offset(data : Bytes) -> Int32? {
  let end = data.length() - 9
  for index in 4..<end {
    if data[index:index + 9] == b"\x0a\x07OSMData"[:] {
      return Some(index - 4)
    }
  }
  None
}

///|
fn pbf_data_tail(data : Bytes) -> Bytes {
  data[pbf_data_offset(data).unwrap():].to_owned()
}

///|
fn old_pbf_prefix_and_error(data : Bytes) -> (Array[Bytes], String?) raise {
  let reader = @osmium.Reader::new(
    @osmium.BytesSource::new(data),
    read_meta=false,
  )
  let prefix = []
  let error = try {
    while reader.read() is Some(buffer) {
      prefix.push(summarize_pbf_buffer(buffer))
    }
    None
  } catch {
    @osmium.OsmError(message) => Some(message)
    other => raise other
  }
  (prefix, error)
}

///|
fn transformed_pbf_prefix_and_error(
  data : Bytes,
) -> (Array[Bytes], String?) raise {
  let prefix = []
  let error = try {
    ignore(
      @osmium.for_each_pbf_transformed(
        @osmium.BytesSource::new(data),
        workers=4U,
        read_meta=false,
        result_capacity=1024 * 1024,
        buffer => Some(summarize_pbf_buffer(buffer)),
        payload => {
          prefix.push(payload)
          true
        },
        buffer => prefix.push(summarize_pbf_buffer(buffer)),
      ),
    )
    None
  } catch {
    @osmium.OsmError(message) => Some(message)
    other => raise other
  }
  (prefix, error)
}

///|
fn encode_test_signed(value : Int64) -> UInt64 {
  if value < 0L {
    ((-(value + 1L)).reinterpret_as_uint64() << 1) | 1UL
  } else {
    value.reinterpret_as_uint64() << 1
  }
}

///|
fn invalid_entity_pbf(group_field : Int32, entity : Bytes) -> Bytes {
  let string_table = encode_message(1, b"")
  let group = encode_message(group_field, entity)
  let block = encode_message(1, string_table) + encode_message(2, group)
  pbf_header + encode_frame(b"OSMData", encode_message(1, block))
}

///|
test "transformed PBF blobs preserve ordered output with parent fallback" {
  let interleaved = pbf_header +
    encode_frame(
      b"OSMData",
      encode_message(1, encode_message(1, encode_message(1, b""))),
    ) +
    pbf_data_tail(pbf_relation) +
    pbf_data_tail(pbf_node) +
    pbf_data_tail(pbf_way) +
    pbf_data_tail(pbf_relation) +
    pbf_data_tail(pbf_multiple)
  let expected = pbf_buffer_summaries(interleaved) catch {
    @osmium.OsmError(message) =>
      fail("old Reader rejected interleaved fixture: " + message)
    other => raise other
  }
  let actual = []
  let stats = @osmium.for_each_pbf_transformed(
    @osmium.BytesSource::new(interleaved),
    workers=4U,
    read_meta=false,
    result_capacity=1024,
    buffer => Some(summarize_pbf_buffer(buffer)),
    payload => {
      actual.push(payload)
      true
    },
    buffer => actual.push(summarize_pbf_buffer(buffer)),
  ) catch {
    @osmium.OsmError(message) =>
      fail("worker reader rejected interleaved fixture: " + message)
    other => raise other
  }
  if @sys.shm_process_id() > 0 {
    assert_true(stats.worker_results > 0)
    assert_true(stats.worker_attempts > 0)
  } else {
    assert_eq(stats.worker_results, 0)
  }
  assert_eq(
    stats.worker_results +
    stats.parent_fallbacks +
    stats.serial_blocks +
    stats.empty_blocks,
    stats.blob_count,
  )
  assert_eq(stats.parent_fallbacks, 0)
  assert_eq(stats.blob_count, expected.length() + 1)
  assert_eq(stats.empty_blocks, 1)
  assert_eq(stats.batch_count, 1)
  assert_eq(actual, expected)
}

///|
test "oversized transformed PBF output falls back without losing the block" {
  let expected = pbf_buffer_summaries(pbf_multiple)
  let actual = []
  let stats = @osmium.for_each_pbf_transformed(
    @osmium.BytesSource::new(pbf_multiple),
    workers=4U,
    read_meta=false,
    result_capacity=1,
    _ => Some(b"too large"[:].to_owned()),
    _ => {
      assert_true(false, msg="oversized payload reached ordered consume")
      true
    },
    buffer => actual.push(summarize_pbf_buffer(buffer)),
  )
  assert_eq(stats.worker_results, 0)
  assert_eq(stats.capacity_failures, stats.worker_attempts)
  if @sys.shm_process_id() > 0 {
    assert_eq(stats.parent_fallbacks, expected.length())
    assert_eq(stats.serial_blocks, 0)
  } else {
    assert_eq(stats.parent_fallbacks, 0)
    assert_eq(stats.serial_blocks, expected.length())
  }
  assert_eq(actual, expected)
}

///|
test "invalid worker payload falls back before block replay" {
  let expected = pbf_buffer_summaries(pbf_multiple)
  let actual = []
  let stats = @osmium.for_each_pbf_transformed(
    @osmium.BytesSource::new(pbf_multiple),
    workers=4U,
    read_meta=false,
    result_capacity=64,
    _ => Some(b"bad"[:].to_owned()),
    payload => {
      if payload.length() == 12 {
        actual.push(payload)
        true
      } else {
        false
      }
    },
    buffer => actual.push(summarize_pbf_buffer(buffer)),
  )
  assert_eq(stats.worker_results, 0)
  assert_eq(stats.parent_fallbacks + stats.serial_blocks, expected.length())
  assert_eq(actual, expected)
}

///|
test "PBF transform reports a truncated tail after consuming the valid prefix" {
  let broken = pbf_multiple + b"\x00\x00"
  let (expected_prefix, expected_error) = old_pbf_prefix_and_error(broken)
  let (actual_prefix, actual_error) = transformed_pbf_prefix_and_error(broken)
  assert_true(expected_error is Some(_))
  assert_eq(actual_error, expected_error)
  assert_eq(actual_prefix, expected_prefix)
}

///|
test "first decode error wins over a later truncated header" {
  let valid_data = pbf_data_tail(pbf_node)
  let invalid_zlib = encode_frame(
    b"OSMData",
    encode_field(2, 10UL) + encode_message(3, b"broken-zlib"),
  )
  let writer = @buffer.Buffer()
  writer.write_bytesview(pbf_header[:])
  for _ in 0..<35 {
    writer.write_bytesview(valid_data[:])
  }
  writer.write_bytesview(invalid_zlib[:])
  writer.write_bytesview(valid_data[:])
  writer.write_bytesview(b"\x00\x00"[:])
  let input = writer.to_bytes()
  let (expected_prefix, expected_error) = old_pbf_prefix_and_error(input)
  let (actual_prefix, actual_error) = transformed_pbf_prefix_and_error(input)
  assert_true(expected_error is Some(_))
  assert_true(expected_error.unwrap().contains("zlib"))
  assert_eq(expected_prefix.length(), 35)
  assert_eq(actual_error, expected_error)
  assert_eq(actual_prefix, expected_prefix)
}

///|
test "negative and overflowing coordinates and references match Reader errors" {
  let positive_overflow_node = encode_field(1, 2UL) +
    encode_field(8, encode_test_signed(2147483648L)) +
    encode_field(9, 0UL)
  let negative_overflow_node = encode_field(1, 2UL) +
    encode_field(8, encode_test_signed(-2147483649L)) +
    encode_field(9, 0UL)
  let overflowing_way_refs = encode_field(1, 2UL) +
    encode_field(8, encode_test_signed(-9223372036854775808L)) +
    encode_field(8, encode_test_signed(-1L))
  for
    (input, expected_message) in [
      (invalid_entity_pbf(1, positive_overflow_node), "coordinate exceeds"),
      (invalid_entity_pbf(1, negative_overflow_node), "coordinate exceeds"),
      (invalid_entity_pbf(3, overflowing_way_refs), "integer overflow"),
    ] {
    let (expected_prefix, expected_error) = old_pbf_prefix_and_error(input)
    let (actual_prefix, actual_error) = transformed_pbf_prefix_and_error(input)
    assert_true(expected_prefix.is_empty())
    assert_true(
      expected_error is Some(message) && message.contains(expected_message),
    )
    assert_eq(actual_prefix, expected_prefix)
    assert_eq(actual_error, expected_error)
  }
}

///|
test "one data blob uses normal serial processing" {
  let expected = pbf_buffer_summaries(pbf_node)
  assert_eq(expected.length(), 1)
  let transform_calls = Ref(0)
  let actual = []
  let stats = @osmium.for_each_pbf_transformed(
    @osmium.BytesSource::new(pbf_node),
    workers=4U,
    read_meta=false,
    result_capacity=1024,
    buffer => {
      transform_calls.val += 1
      Some(summarize_pbf_buffer(buffer))
    },
    payload => {
      actual.push(payload)
      true
    },
    buffer => actual.push(summarize_pbf_buffer(buffer)),
  )
  assert_eq(stats.worker_results, 0)
  assert_eq(stats.worker_attempts, 0)
  assert_eq(stats.parent_fallbacks, 0)
  assert_eq(stats.serial_blocks, 1)
  assert_eq(stats.batch_count, 1)
  assert_eq(stats.blob_count, 1)
  assert_eq(stats.empty_blocks, 0)
  assert_eq(stats.capacity_failures, 0)
  assert_eq(transform_calls.val, 0)
  assert_eq(actual, expected)
}

///|
test "blob byte batching is independent of a twelve worker budget" {
  let input_writer = @buffer.Buffer()
  input_writer.write_bytesview(pbf_header[:])
  let one_blob = pbf_data_tail(pbf_node)
  for _ in 0..<33 {
    input_writer.write_bytesview(one_blob[:])
  }
  let input = input_writer.to_bytes()
  let expected = pbf_buffer_summaries(input)
  let actual = []
  let stats = @osmium.for_each_pbf_transformed(
    @osmium.BytesSource::new(input),
    workers=12U,
    read_meta=false,
    result_capacity=4 * 1024 * 1024,
    buffer => Some(summarize_pbf_buffer(buffer)),
    payload => {
      actual.push(payload)
      true
    },
    buffer => actual.push(summarize_pbf_buffer(buffer)),
  )
  assert_eq(stats.blob_count, 33)
  assert_eq(stats.batch_count, 2)
  assert_eq(actual, expected)
  assert_eq(
    stats.worker_results +
    stats.parent_fallbacks +
    stats.serial_blocks +
    stats.empty_blocks,
    stats.blob_count,
  )
  assert_eq(stats.parent_fallbacks, 0)
  assert_eq(stats.empty_blocks, 0)
  assert_eq(stats.capacity_failures, 0)
  if @sys.shm_process_id() > 0 {
    assert_eq(stats.worker_attempts, 32)
    assert_eq(stats.worker_results, 32)
    assert_eq(stats.serial_blocks, 1)
  } else {
    assert_eq(stats.worker_attempts, 0)
    assert_eq(stats.worker_results, 0)
    assert_eq(stats.serial_blocks, 33)
  }
}
