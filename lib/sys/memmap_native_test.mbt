// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/mmap_memory_allocator.cpp, src/engine/datafacade/process_memory_allocator.cpp

///|
test "read-only file mappings keep the bytes accessible after unlink" {
  let path = "lib/sys/.test-memmap-\{@sys.shm_process_id()}"
  let content = b"mapped\x00bytes\xff"
  let descriptor = @sys.fileio_open(path, true, true, false, true, false)
  defer (@sys.fileio_remove(path) catch { _ => () })
  {
    defer @sys.fileio_close(descriptor)
    assert_eq(@sys.mmap_file_readonly(path), (0L, 0L))
    @sys.munmap_file(0L, 0L)
    assert_eq(
      @sys.fileio_write(descriptor, content, content.length().to_int64()),
      content.length().to_int64(),
    )
  }
  let (address, length) = @sys.mmap_file_readonly(path)
  defer @sys.munmap_file(address, length)
  assert_true(address != 0L)
  assert_eq(length, content.length().to_int64())
  @sys.fileio_remove(path)
  let bytes = Bytes::make(content.length(), 0)
  @sys.shm_read(address, 0, bytes, bytes.length())
  assert_eq(bytes, content)
  let error = try {
    ignore(@sys.mmap_file_readonly(path))
    None
  } catch {
    @base.Exception::Exception(message) => Some(message)
    error => raise error
  }
  assert_eq(error, Some("File \{path} mapping failed: errno 2"))
}

///|
test "zeroed memory is writable and zero-byte requests can be freed" {
  let empty = @sys.mem_alloc_zeroed(0L)
  defer @sys.mem_free(empty)
  assert_true(empty != 0L)

  let content = b"\x01\x7f\x80\xff"
  let address = @sys.mem_alloc_zeroed(content.length().to_int64())
  defer @sys.mem_free(address)
  assert_true(address != 0L)
  let bytes = Bytes::make(content.length(), 255)
  @sys.shm_read(address, 0, bytes, bytes.length())
  assert_eq(bytes, b"\x00\x00\x00\x00")
  @sys.shm_write(address, 0, content, content.length())
  @sys.shm_read(address, 0, bytes, bytes.length())
  assert_eq(bytes, content)
}
