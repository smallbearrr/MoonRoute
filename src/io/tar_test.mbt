// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/storage/tar.cpp

///|
test "unit_tests/storage/tar.cpp::tar/list_tar_file" {
  let reader = TarFileReader::new(
    "src/io/testdata/tar_test.tar",
    HasNoFingerprint,
  )
  defer (reader.close() catch { _ => () })
  let entries = reader.list()
  assert_eq(entries.length(), 3)
  assert_eq(entries[0].name, "foo_1.txt")
  assert_eq(entries[1].name, "bla/foo_2.txt")
  assert_eq(entries[2].name, "foo_3.txt")
  assert_eq(entries[0].size, 4L)
  assert_eq(entries[1].size, 4L)
  assert_eq(entries[2].size, 4L)
  assert_eq(entries[0].offset, 0x200L)
  assert_eq(entries[1].offset, 0x600L)
  assert_eq(entries[2].offset, 0xa00L)
}

///|
test "unit_tests/storage/tar.cpp::tar/read_tar_file" {
  let reader = TarFileReader::new(
    "src/io/testdata/tar_test.tar",
    HasNoFingerprint,
  )
  defer (reader.close() catch { _ => () })
  assert_eq(reader.read_entry_bytes("foo_1.txt"), b"bla\n")
  assert_eq(reader.read_entry_bytes("foo_3.txt"), b"foo\n")
  assert_eq(reader.read_entry_bytes("bla/foo_2.txt"), b"baz\n")
}

///|
test "unit_tests/storage/tar.cpp::tar/write_tar_file" {
  let path = "tar_write_test.tar"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let single_64bit_integer = 0xDEADBEEFAABBCCDDUL
  let single_32bit_integer = 0xDEADBEEFU
  let vector_32bit = [0U, 1U, 2U, 3U, 4U, 1U << 30, 0U, 1U << 22, 0xFFFFFFFFU]
  let vector_64bit = [
    0UL,
    1UL,
    2UL,
    3UL,
    4UL,
    1UL << 62,
    0UL,
    1UL << 22,
    0xFFFFFFFFFFFFFFFFUL,
  ]
  let writer = TarFileWriter::new(path, GenerateFingerprint)
  writer.write_from("foo/single_64bit_integer", [single_64bit_integer])
  writer.write_from("bar/single_32bit_integer", [single_32bit_integer])
  writer.write_element_count64(
    "baz/bla/64bit_vector",
    vector_64bit.length().to_uint64(),
  )
  writer.write_from("baz/bla/64bit_vector", vector_64bit)
  writer.write_element_count64(
    "32bit_vector",
    vector_32bit.length().to_uint64(),
  )
  writer.write_from("32bit_vector", vector_32bit)
  writer.finish()
  let reader = TarFileReader::new(path, VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let result_32bit : Array[UInt32] = reader.read_into(
    "bar/single_32bit_integer",
  )
  let result_64bit : Array[UInt64] = reader.read_into(
    "foo/single_64bit_integer",
  )
  assert_eq(result_32bit[0], single_32bit_integer)
  assert_eq(result_64bit[0], single_64bit_integer)
  let count64 = reader.read_element_count64("baz/bla/64bit_vector")
  let result_vector64 : Array[UInt64] = reader.read_into(
    "baz/bla/64bit_vector",
    count=count64.to_int(),
  )
  let count32 = reader.read_element_count64("32bit_vector")
  let result_vector32 : Array[UInt32] = reader.read_into(
    "32bit_vector",
    count=count32.to_int(),
  )
  assert_eq(result_vector64, vector_64bit)
  assert_eq(result_vector32, vector_32bit)
}

///|
test "unit_tests/storage/tar.cpp::tar/write_large_tar_file" {
  let path = "tar_large_write_test.tar"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let values = [
    0UL,
    1UL,
    2UL,
    3UL,
    4UL,
    1UL << 62,
    0UL,
    1UL << 22,
    0xFFFFFFFFFFFFFFFFUL,
    0xFF00FF0000FF00FFUL,
  ]
  for value in 11..<=70 {
    values.push(value.to_uint64())
  }
  let writer = TarFileWriter::new(path, GenerateFingerprint)
  writer.write_element_count64(
    "baz/bla/64bit_vector",
    values.length().to_uint64(),
  )
  writer.write_from("baz/bla/64bit_vector", values)
  writer.finish()
  let reader = TarFileReader::new(path, VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let count = reader.read_element_count64("baz/bla/64bit_vector")
  let result : Array[UInt64] = reader.read_into(
    "baz/bla/64bit_vector",
    count=count.to_int(),
  )
  assert_eq(result, values)
}

///|
test "unit_tests/storage/tar.cpp::tar/write_huge_tar_file" {
  // The source case is disabled by default because it writes 10 GiB.
  let _disabled = fn() -> Unit raise {
    let path = "tar_huge_write_test.tar"
    defer (@sys.fileio_remove(path) catch { _ => () })
    let mut reference_checksum = 0UL
    let mut value = 0UL
    let writer = TarFileWriter::new(path, GenerateFingerprint)
    writer.write_streaming("huge_data", 10UL * 1024UL * 1024UL * 1024UL / 8UL, () => {
      reference_checksum = reference_checksum + value
      let result = value
      value = value + 1UL
      result
    })
    writer.finish()
    let reader = TarFileReader::new(path, VerifyFingerprint)
    defer (reader.close() catch { _ => () })
    let mut checksum = 0UL
    reader.read_streaming("huge_data", (value : UInt64) => {
      checksum = checksum + value
    })
    assert_eq(checksum, reference_checksum)
  }
}
