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
