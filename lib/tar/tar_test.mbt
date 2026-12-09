// MoonRoute infrastructure, no OSRM source.

///|
fn checked_header(header : Bytes, kind : Byte) -> Bytes {
  let bytes : Array[Byte] = []
  for byte in header[:512] {
    bytes.push(byte)
  }
  bytes[156] = kind
  for i in 148..<156 {
    bytes[i] = b' '
  }
  let mut checksum = 0
  for byte in bytes {
    checksum += byte.to_int()
  }
  for i = 153; i >= 148; i = i - 1 {
    bytes[i] = (48 + checksum % 8).to_byte()
    checksum = checksum / 8
  }
  bytes[154] = b'\x00'
  bytes[155] = b' '
  Bytes::from_array(bytes[:])
}

///|
fn base256_header(name : String, size : Int64) -> Bytes raise {
  let header = @tar.encode_entry_header(name, 0L)
  let bytes : Array[Byte] = []
  for byte in header[:] {
    bytes.push(byte)
  }
  for i in 124..<136 {
    bytes[i] = b'\x00'
  }
  bytes[124] = b'\x80'
  let mut value = size
  for i = 135; i >= 125; i = i - 1 {
    bytes[i] = (value % 256L).to_int().to_byte()
    value = value / 256L
  }
  checked_header(Bytes::from_array(bytes[:]), b'0')
}

///|
fn pax_record(key : String, value : String) -> Bytes {
  let body = @utf8.encode("\{key}=\{value}\n"[:])
  let fixed_length = body.length() + 1
  let mut length = fixed_length + 1
  while length != fixed_length + length.to_string().length() {
    length = fixed_length + length.to_string().length()
  }
  let output = @buffer.Buffer()
  output.write_string_utf8("\{length} "[:])
  output.write_bytesview(body[:])
  output.to_bytes()
}

///|
fn append_padded(buffer : @buffer.Buffer, bytes : BytesView) -> Unit {
  buffer.write_bytesview(bytes)
  let padding = (512 - bytes.length() % 512) % 512
  buffer.write_bytesview(Bytes::make(padding, b'\x00')[:])
}

///|
test "writer output can be indexed in file order" {
  let chunks : Array[Bytes] = []
  let writer = @tar.TarWriter::new(chunk => chunks.push(chunk.to_owned()))
  writer.begin_entry("first", 4L)
  writer.write(b"one\n"[:])
  writer.end_entry()
  writer.begin_entry("dir/second", 3L)
  writer.write(b"two"[:])
  writer.end_entry()
  writer.begin_entry("empty", 0L)
  writer.end_entry()
  writer.finish()

  let content : Array[Byte] = []
  for chunk in chunks {
    for byte in chunk {
      content.push(byte)
    }
  }
  let archive = Bytes::from_array(content[:])
  let index = @tar.read_index(archive.length().to_int64(), (offset, count) => {
    let start = offset.to_int()
    let end = start + count
    archive.get_view(start~, end~).unwrap().to_owned()
  })
  let entries = index.entries()
  assert_eq(entries.length(), 3)
  assert_eq(entries[0].name, "first")
  assert_eq(entries[0].size, 4L)
  assert_eq(entries[0].data_offset, 512L)
  assert_eq(entries[1].name, "dir/second")
  assert_eq(entries[1].data_offset, 1536L)
  assert_eq(entries[2].name, "empty")
  assert_eq(entries[2].size, 0L)
  assert_eq(index.find("dir/second").unwrap().name, "dir/second")
  assert_eq(archive.length() % 10240, 0)
}

///|
test "header encoding supports pax names and large sizes" {
  let mut name_100 = ""
  let mut name_101 = ""
  let mut prefix_155 = ""
  for _ in 0..<100 {
    name_100 = name_100 + "a"
    name_101 = name_101 + "a"
  }
  name_101 = name_101 + "a"
  for _ in 0..<155 {
    prefix_155 = prefix_155 + "p"
  }
  let split_name = "a/" + name_100[:99].to_owned()
  let max_prefix_name = prefix_155 + "/" + name_100
  let mut non_ascii_name = ""
  for _ in 0..<50 {
    non_ascii_name = non_ascii_name + "é"
  }
  assert_eq(@tar.encode_entry_header(name_100, 0L).length(), 512)
  assert_eq(@tar.encode_entry_header(split_name, 0L).length(), 512)
  assert_true(@tar.encode_entry_header(name_101, 0L).length() >= 1024)
  assert_eq(@tar.encode_entry_header(max_prefix_name, 0L).length(), 512)
  assert_eq(@tar.encode_entry_header(non_ascii_name, 0L).length(), 512)
  let large_header = @tar.encode_entry_header("big", 10737418240L)
  assert_true(large_header.length() >= 1024)
  assert_eq(large_header[512:532], b"20 size=10737418240\n"[:])

  let path_archive = @buffer.Buffer()
  path_archive.write_bytesview(@tar.encode_entry_header(name_101, 0L)[:])
  path_archive.write_bytesview(Bytes::make(1024, b'\x00')[:])
  let bytes = path_archive.to_bytes()
  let index = @tar.read_index(bytes.length().to_int64(), (offset, count) => {
    bytes[offset.to_int():offset.to_int() + count].to_owned()
  })
  assert_eq(index.entries()[0].name, name_101)
}

///|
test "sample archive exposes file offsets without reading file data" {
  let mut data_reads = 0
  let index = @tar.read_index(sample_tar.length().to_int64(), (offset, count) => {
    let request_end = offset + count.to_int64()
    if (offset < 1024L && request_end > 512L) ||
      (offset < 2048L && request_end > 1536L) ||
      (offset < 3072L && request_end > 2560L) {
      data_reads += 1
    }
    let start = offset.to_int()
    sample_tar[start:start + count].to_owned()
  })
  let entries = index.entries()
  assert_eq(entries.length(), 3)
  assert_eq(entries[0].name, "foo_1.txt")
  assert_eq(entries[0].size, 4L)
  assert_eq(entries[0].data_offset, 512L)
  assert_eq(entries[1].name, "bla/foo_2.txt")
  assert_eq(entries[1].size, 4L)
  assert_eq(entries[1].data_offset, 1536L)
  assert_eq(entries[2].name, "foo_3.txt")
  assert_eq(entries[2].size, 4L)
  assert_eq(entries[2].data_offset, 2560L)
  assert_eq(index.find("bla/foo_2.txt").unwrap().data_offset, 1536L)
  assert_eq(sample_tar[512:516], b"bla\n"[:])
  assert_eq(sample_tar[1536:1540], b"baz\n"[:])
  assert_eq(sample_tar[2560:2564], b"foo\n"[:])
  assert_eq(data_reads, 0)
}

///|
test "large pax entries are skipped with 64 bit offsets" {
  let big_size = 10737418240L
  let big_header = @tar.encode_entry_header("big", big_size)
  let following_header = @tar.encode_entry_header("after", 0L)
  let first_data = big_header.length().to_int64()
  let following_offset = first_data + big_size
  let archive_size = following_offset +
    following_header.length().to_int64() +
    10240L
  let index = @tar.read_index(archive_size, (offset, count) => {
    let start = offset
    let end = start + count.to_int64()
    if end <= big_header.length().to_int64() {
      big_header[offset.to_int():end.to_int()].to_owned()
    } else if start >= following_offset &&
      end <= following_offset + following_header.length().to_int64() {
      following_header[(start - following_offset).to_int():(end -
      following_offset).to_int()].to_owned()
    } else {
      Bytes::make(count, b'\x00')
    }
  })
  let entries = index.entries()
  assert_eq(entries.length(), 2)
  assert_eq(entries[0].name, "big")
  assert_eq(entries[0].size, big_size)
  assert_eq(entries[0].data_offset, first_data)
  assert_eq(entries[1].name, "after")
  assert_eq(entries[1].data_offset, following_offset + 512L)
}

///|
test "writer enforces entry lengths and finished state" {
  let writer = @tar.TarWriter::new(_ => ())
  writer.begin_entry("short", 2L)
  let short_finish_fails = try {
    writer.end_entry()
    false
  } catch {
    _ => true
  }
  assert_true(short_finish_fails)
  let overrun_fails = try {
    writer.write(b"abc"[:])
    false
  } catch {
    _ => true
  }
  assert_true(overrun_fails)
  writer.write(b"ok"[:])
  writer.end_entry()
  writer.finish()
  let after_finish_fails = try {
    writer.begin_entry("later", 0L)
    false
  } catch {
    _ => true
  }
  assert_true(after_finish_fails)
}

///|
test "name and size validation rejects invalid values" {
  let empty_name_fails = try {
    let _ = @tar.encode_entry_header("", 0L)
    false
  } catch {
    _ => true
  }
  let trailing_slash_fails = try {
    let _ = @tar.encode_entry_header("folder/", 0L)
    false
  } catch {
    _ => true
  }
  let negative_size_fails = try {
    let _ = @tar.encode_entry_header("file", -1L)
    false
  } catch {
    _ => true
  }
  assert_true(empty_name_fails)
  assert_true(trailing_slash_fails)
  assert_true(negative_size_fails)
}

///|
test "gnu long names and global pax paths are applied" {
  let long_name = "long/" + "n".repeat(110)
  let long_bytes = @utf8.encode(long_name[:])
  let archive = @buffer.Buffer()
  let long_header = checked_header(
    @tar.encode_entry_header("long-link", long_bytes.length().to_int64()),
    b'L',
  )
  archive.write_bytesview(long_header[:])
  append_padded(archive, long_bytes[:])
  archive.write_bytesview(@tar.encode_entry_header("placeholder", 0L)[:])

  let path_record = pax_record("path", "global/name")
  let global_header = checked_header(
    @tar.encode_entry_header("global", path_record.length().to_int64()),
    b'g',
  )
  archive.write_bytesview(global_header[:])
  append_padded(archive, path_record[:])
  archive.write_bytesview(@tar.encode_entry_header("base-name", 0L)[:])
  archive.write_bytesview(Bytes::make(1024, b'\x00')[:])

  let bytes = archive.to_bytes()
  let index = @tar.read_index(bytes.length().to_int64(), (offset, count) => {
    bytes[offset.to_int():offset.to_int() + count].to_owned()
  })
  let entries = index.entries()
  assert_eq(entries.length(), 2)
  assert_eq(entries[0].name, long_name)
  assert_eq(entries[1].name, "global/name")
}

///|
test "base 256 sizes and non regular entries are handled" {
  let size = 10737418240L
  let header = base256_header("huge", size)
  let index = @tar.read_index(512L + size, (offset, count) => {
    if offset == 0L {
      header[:count].to_owned()
    } else {
      Bytes::make(count, b'\x00')
    }
  })
  assert_eq(index.entries()[0].size, size)

  let archive = @buffer.Buffer()
  archive.write_bytesview(
    checked_header(@tar.encode_entry_header("folder", 0L), b'5')[:],
  )
  archive.write_bytesview(
    checked_header(@tar.encode_entry_header("link", 0L), b'2')[:],
  )
  archive.write_bytesview(@tar.encode_entry_header("file", 0L)[:])
  archive.write_bytesview(Bytes::make(1024, b'\x00')[:])
  let bytes = archive.to_bytes()
  let files = @tar.read_index(bytes.length().to_int64(), (offset, count) => {
    bytes[offset.to_int():offset.to_int() + count].to_owned()
  }).entries()
  assert_eq(files.length(), 1)
  assert_eq(files[0].name, "file")
}

///|
test "duplicate names keep all entries and find the last" {
  let chunks : Array[Bytes] = []
  let writer = @tar.TarWriter::new(chunk => chunks.push(chunk.to_owned()))
  writer.begin_entry("same", 1L)
  writer.write(b"a"[:])
  writer.end_entry()
  writer.begin_entry("same", 2L)
  writer.write(b"bc"[:])
  writer.end_entry()
  writer.finish()
  let archive : Array[Byte] = []
  for chunk in chunks {
    for byte in chunk {
      archive.push(byte)
    }
  }
  let bytes = Bytes::from_array(archive[:])
  let index = @tar.read_index(bytes.length().to_int64(), (offset, count) => {
    bytes[offset.to_int():offset.to_int() + count].to_owned()
  })
  assert_eq(index.entries().length(), 2)
  assert_eq(index.find("same").unwrap().size, 2L)
}

///|
test "writer pads block boundaries and streams large entries" {
  let sizes = [511, 512, 513, 65537]
  let chunks : Array[Bytes] = []
  let writer = @tar.TarWriter::new(chunk => chunks.push(chunk.to_owned()))
  for i, size in sizes {
    writer.begin_entry("entry-\{i}", size.to_int64())
    writer.write(Bytes::make(size, b'x')[:])
    writer.end_entry()
  }
  writer.finish()
  let archive : Array[Byte] = []
  for chunk in chunks {
    for byte in chunk {
      archive.push(byte)
    }
  }
  let bytes = Bytes::from_array(archive[:])
  let index = @tar.read_index(bytes.length().to_int64(), (offset, count) => {
    bytes[offset.to_int():offset.to_int() + count].to_owned()
  })
  let entries = index.entries()
  assert_eq(entries.length(), sizes.length())
  for i, size in sizes {
    assert_eq(entries[i].name, "entry-\{i}")
    assert_eq(entries[i].size, size.to_int64())
  }
  assert_eq(bytes.length() % 10240, 0)
}

///|
test "truncated headers and invalid checksums are rejected" {
  let short = Bytes::make(100, b'\x00')
  let truncated = try {
    let _ = @tar.read_index(100L, (_, _) => short)
    false
  } catch {
    @tar.TarError(@tar.TarErrorKind::Truncated, _) => true
    _ => false
  }
  assert_true(truncated)

  let header = @tar.encode_entry_header("bad", 0L)
  let damaged : Array[Byte] = []
  for byte in header[:] {
    damaged.push(byte)
  }
  damaged[0] = b'B'
  let bytes = Bytes::from_array(damaged[:])
  let corrupt = try {
    let _ = @tar.read_index(512L, (offset, count) => {
      bytes[offset.to_int():offset.to_int() + count].to_owned()
    })
    false
  } catch {
    @tar.TarError(@tar.TarErrorKind::Corrupt, _) => true
    _ => false
  }
  assert_true(corrupt)

  let invalid_utf8 = checked_header(
    @tar.encode_entry_header("bad-name", 0L),
    b'0',
  )
  let invalid_name : Array[Byte] = []
  for byte in invalid_utf8[:] {
    invalid_name.push(byte)
  }
  invalid_name[0] = b'\xff'
  let invalid_header = checked_header(Bytes::from_array(invalid_name[:]), b'0')
  let invalid_bytes = Bytes::from_array(invalid_header.to_array())
  let bad_name = try {
    let _ = @tar.read_index(512L, (offset, count) => {
      invalid_bytes[offset.to_int():offset.to_int() + count].to_owned()
    })
    false
  } catch {
    @tar.TarError(@tar.TarErrorKind::Corrupt, _) => true
    _ => false
  }
  assert_true(bad_name)
}
