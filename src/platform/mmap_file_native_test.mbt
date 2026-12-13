// MoonRoute infrastructure, no OSRM source.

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
