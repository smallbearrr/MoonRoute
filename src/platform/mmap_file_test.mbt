///|
test "mmap_file reads an existing file" {
  let path = "platform_mmap_file_readonly.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let seed : @platform.MappedFile[UInt32] = @platform.mmap_file_new(path, 8)
  seed.view()[0] = 7U
  seed.view()[1] = 19U
  seed.close()

  let view : @base.VectorView[UInt32] = @platform.mmap_file(path)
  assert_eq(view.size(), 2)
  assert_eq(view[0], 7U)
  assert_eq(view[1], 19U)
}

///|
fn write_mapping_fixture(path : String, bytes : Bytes) -> Unit raise {
  let descriptor = @sys.fileio_open(path, true, true, true, false, false)
  let written = {
    errdefer (@sys.fileio_close(descriptor) catch { _ => () })
    @sys.fileio_write(descriptor, bytes, bytes.length().to_int64())
  }
  @sys.fileio_close(descriptor)
  assert_eq(written, bytes.length().to_int64())
}

///|
test "mmap_file creates a sized file and writes it back" {
  let path = "platform_mmap_file_new.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let mapping : @platform.MappedFile[UInt32] = @platform.mmap_file_new(path, 9)
  let (size, _) = @sys.stat_path(path)
  assert_eq(size, 9L)
  assert_eq(mapping.view().size(), 2)
  assert_eq(mapping.view()[0], 0U)
  assert_eq(mapping.view()[1], 0U)
  mapping.view()[0] = 41U
  mapping.view()[1] = 73U
  mapping.close()

  let view : @base.VectorView[UInt32] = @platform.mmap_file(path)
  assert_eq(view.size(), 2)
  assert_eq(view[0], 41U)
  assert_eq(view[1], 73U)
}

///|
test "mmap_file updates an existing writable file" {
  let path = "platform_mmap_file_readwrite.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let seed : @platform.MappedFile[UInt32] = @platform.mmap_file_new(path, 8)
  seed.view()[0] = 3U
  seed.view()[1] = 5U
  seed.close()

  let mapping : @platform.MappedFile[UInt32] = @platform.mmap_file_readwrite(
    path,
  )
  mapping.view()[1] = 11U
  mapping.close()

  let view : @base.VectorView[UInt32] = @platform.mmap_file(path)
  assert_eq(view[0], 3U)
  assert_eq(view[1], 11U)
}

///|
async test "writable mapping checks write permissions on open" {
  if @sys.fileio_platform() == Windows {
    return
  }
  let path = "platform_mmap_permissions.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  write_mapping_fixture(path, b"\x01\x00\x00\x00")
  @fs.chmod(path, 0o444)
  let view : @base.VectorView[UInt32] = @platform.mmap_file(path)
  assert_eq(view[0], 1U)
  try
    (@platform.mmap_file_readwrite(path) : @platform.MappedFile[UInt32])
  catch {
    @base.Exception::Exception(message) =>
      assert_true(
        message.has_prefix("File \{path} mapping failed: open failed"),
      )
    error => raise error
  } noraise {
    _ => fail("expected writable open to fail")
  }
}

///|
async test "writable mapping can retry close after permissions change" {
  if @sys.fileio_platform() == Windows {
    return
  }
  let path = "platform_mmap_retry_close.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  write_mapping_fixture(path, b"\x01\x00\x00\x00")
  let mapping : @platform.MappedFile[UInt32] = @platform.mmap_file_readwrite(
    path,
  )
  mapping.view()[0] = 2U
  @fs.chmod(path, 0o444)
  try mapping.close() catch {
    @base.Exception::Exception(message) =>
      assert_true(
        message.has_prefix("File \{path} mapping failed: open failed"),
      )
    error => raise error
  } noraise {
    _ => fail("expected writeback to fail")
  }
  @fs.chmod(path, 0o644)
  mapping.close()
  let updated : @base.VectorView[UInt32] = @platform.mmap_file(path)
  assert_eq(updated[0], 2U)
}

///|
test "later writeback replaces all complete elements and preserves trailing bytes" {
  let path = "platform_mmap_trailing.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  write_mapping_fixture(path, b"\x01\x00\x00\x00\x02\x00\x00\x00\xfa")
  let first : @platform.MappedFile[UInt32] = @platform.mmap_file_readwrite(path)
  let second : @platform.MappedFile[UInt32] = @platform.mmap_file_readwrite(
    path,
  )
  assert_eq(second.view().size(), 2)
  first.view()[0] = 3U
  first.view()[1] = 5U
  first.close()
  second.view()[0] = 1U
  second.flush()
  let flushed : @base.VectorView[Byte] = @platform.mmap_file(path)
  assert_eq(flushed.data().to_owned(), [1, 0, 0, 0, 2, 0, 0, 0, 250])
  second.view()[1] = 4U
  second.close()
  let bytes : @base.VectorView[Byte] = @platform.mmap_file(path)
  assert_eq(bytes.data().to_owned(), [1, 0, 0, 0, 4, 0, 0, 0, 250])
}

///|
async test "writeback reopens the mapping path" {
  if @sys.fileio_platform() == Windows {
    return
  }
  let path = "platform_mmap_rename.tmp"
  let old_path = "platform_mmap_renamed.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  defer (@sys.fileio_remove(old_path) catch { _ => () })
  write_mapping_fixture(path, b"\x01")
  let mapping : @platform.MappedFile[Byte] = @platform.mmap_file_readwrite(path)
  @fs.rename(path, old_path)
  write_mapping_fixture(path, b"\x02")
  mapping.view()[0] = 3
  mapping.close()
  let original : @base.VectorView[Byte] = @platform.mmap_file(old_path)
  let replacement : @base.VectorView[Byte] = @platform.mmap_file(path)
  assert_eq(original.data().to_owned(), [1])
  assert_eq(replacement.data().to_owned(), [3])
}

///|
priv struct CheckedByte(Bytes)

///|
impl @platform.Bytewise for CheckedByte with fn byte_width() {
  1
}

///|
impl @platform.Bytewise for CheckedByte with fn to_bytes(self) {
  self.0
}

///|
impl @platform.Bytewise for CheckedByte with fn from_bytes(bytes) {
  if bytes[0] != 1 {
    raise @base.exception("expected byte 01")
  }
  CheckedByte(bytes.to_owned())
}

///|
fn expect_mapping_error(
  action : () -> Unit raise,
  path : String,
  reason : String,
) -> Unit raise {
  try action() catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "File \{path} mapping failed: \{reason}")
    error => raise error
  } noraise {
    _ => fail("expected mapping failure")
  }
}

///|
test "mapping entry points wrap codec errors" {
  let path = "platform_mmap_decode.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  write_mapping_fixture(path, b"\x02")
  expect_mapping_error(
    () => {
      let _ : @base.VectorView[CheckedByte] = @platform.mmap_file(path)
    },
    path,
    "expected byte 01",
  )
  expect_mapping_error(
    () => {
      let mapping : @platform.MappedFile[CheckedByte] = @platform.mmap_file_readwrite(
        path,
      )
      mapping.close()
    },
    path,
    "expected byte 01",
  )
  expect_mapping_error(
    () => {
      let mapping : @platform.MappedFile[CheckedByte] = @platform.mmap_file_new(
        path, 1,
      )
      mapping.close()
    },
    path,
    "expected byte 01",
  )
}

///|
test "flush rejects an element whose encoding changes width" {
  let path = "platform_mmap_wrong_width.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  write_mapping_fixture(path, b"\x01\x01")
  let mapping : @platform.MappedFile[CheckedByte] = @platform.mmap_file_readwrite(
    path,
  )
  mapping.view()[0] = CheckedByte(b"\x01\x01")
  expect_mapping_error(
    () => mapping.flush(),
    path,
    "invalid encoded element width",
  )
  let (size, _) = @sys.stat_path(path)
  assert_eq(size, 2L)
  mapping.view()[0] = CheckedByte(b"\x01")
  mapping.close()
}
