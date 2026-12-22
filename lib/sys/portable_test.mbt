// MoonRoute infrastructure, no OSRM source.

///|
test "portable grouped execution leaves fallback in the caller" {
  let output = ForkJoinBuffer::new(2, 4)
  defer output.close()
  let mut called = false
  assert_false(spmd_run_groups(2, 4, output, (_, _, _) => called = true))
  assert_false(called)
  output.set_int(1, 42)
  assert_eq(output.get_int(1), 42)
}

///|
test "portable file access and platform defaults" {
  vfs_clear()
  assert_true(vfs_enabled())
  vfs_put("readable", b"abcdef")
  let reader = fileio_open("readable", false, false, false, false, false)
  assert_eq(fstat_descriptor(reader), (6L, true))
  let buffer = Bytes::make(3, 0)
  assert_eq(fileio_read(reader, buffer, 3L), 3L)
  assert_eq(buffer, b"abc")
  assert_eq(fileio_seek(reader, 2L), 2L)
  let second = Bytes::make(4, 0)
  assert_eq(fileio_read(reader, second, 4L), 4L)
  assert_eq(second, b"cdef")
  assert_eq(fileio_read(reader, second, 4L), 0L)
  fileio_close(reader)
  let writer = fileio_open("written", true, true, true, false, false)
  assert_eq(fileio_write(writer, b"old", 3L), 3L)
  assert_eq(vfs_get("written"), Some(b"old"))
  let _ = fileio_seek(writer, 0L)
  assert_eq(fileio_write(writer, b"new", 3L), 3L)
  assert_eq(vfs_get("written"), Some(b"new"))
  fileio_close(writer)
  assert_eq(stat_path("written"), (3L, true))
  let truncating = fileio_open("written", true, false, true, false, false)
  fileio_close(truncating)
  assert_eq(vfs_get("written"), Some(b""))
  vfs_put("written", b"append")
  let appending = fileio_open("written", true, false, false, false, false)
  let _ = fileio_seek(appending, 6L)
  assert_eq(fileio_write(appending, b"ed", 2L), 2L)
  assert_eq(vfs_get("written"), Some(b"appended"))
  fileio_close(appending)
  let open_before_remove = fileio_open(
    "written", false, false, false, false, false,
  )
  assert_eq(fileio_remove("written"), ())
  let after_unlink = Bytes::make(8, 0)
  assert_eq(fileio_read(open_before_remove, after_unlink, 8L), 8L)
  assert_eq(after_unlink, b"appended")
  fileio_close(open_before_remove)
  assert_true(vfs_get("written") is None)
  let missing_fails = try {
    let _ = fileio_open("written", false, false, false, false, false)
    false
  } catch {
    _ => true
  }
  assert_true(missing_fails)
  assert_eq(fs_mkdir("folder"), 0)
  vfs_put("folder/data", b"x")
  assert_eq(fs_path_status("folder"), 0)
  assert_eq(fs_is_directory("folder"), true)
  assert_eq(fs_rmdir("folder"), -39)
  let _ = vfs_remove("folder/data")
  assert_eq(fs_rmdir("folder"), 0)
  assert_eq(fs_path_status("parent/child"), -2)
  vfs_put("parent", b"file")
  assert_eq(fs_path_status("parent/child"), -20)
  assert_true(is_regular_file("parent"))
  assert_false(is_regular_file("missing"))
  assert_eq(stdout_isatty(), false)
  assert_eq(peak_resident_memory_bytes(), None)
  assert_eq(operating_system(), 0)
  assert_eq(is_little_endian(), Some(true))
  assert_eq(pointer_bytes(), 4)
  assert_eq(hardware_concurrency(), 0U)
  assert_eq(shm_process_id(), 0)
  assert_eq(local_time("UTC", 0L).unwrap().utc_offset_seconds, 0)
  assert_eq(local_time("", 0L).unwrap().year, 1970)
  assert_true(local_time("America/New_York", 0L) is None)
  let shared_memory_fails = try {
    let _ = shm_open("unused")
    false
  } catch {
    _ => true
  }
  assert_true(shared_memory_fails)
  let shared_layout_fails = try {
    let _ = shm_cond_offset()
    false
  } catch {
    _ => true
  }
  assert_true(shared_layout_fails)
  let system_v_shared_memory_fails = try {
    let _ = sysv_key("unused", 1U.to_uint16())
    false
  } catch {
    _ => true
  }
  assert_true(system_v_shared_memory_fails)
  let system_v_status_fails = try {
    let _ = sysv_shm_stat_result(0)
    false
  } catch {
    _ => true
  }
  assert_true(system_v_status_fails)
  let system_v_remove_fails = try {
    let _ = sysv_shm_remove(0)
    false
  } catch {
    _ => true
  }
  assert_true(system_v_remove_fails)
  let system_v_lock_fails = try {
    let _ = sysv_shm_lock(0)
    false
  } catch {
    _ => true
  }
  assert_true(system_v_lock_fails)
  vfs_clear()
}

///|
test "portable realpath normalizes existing paths from the virtual root" {
  @sys.vfs_clear()
  defer @sys.vfs_clear()
  let relative = "./folder//temporary/../file"
  @sys.vfs_put(relative, b"data")
  assert_eq(@sys.fs_realpath(relative), "/folder/file")
  let absolute = "//folder/../../file"
  @sys.vfs_put(absolute, b"data")
  assert_eq(@sys.fs_realpath(absolute), "/file")
  assert_eq(@sys.fs_realpath("."), "/")
  let error = try {
    ignore(@sys.fs_realpath("folder/missing"))
    None
  } catch {
    @base.Exception::Exception(message) => Some(message)
    error => raise error
  }
  assert_eq(error, Some("cannot resolve path 'folder/missing' (errno 2)"))
}

///|
test "portable absolute path preserves components" {
  assert_eq(fs_absolute("./missing/../leaf"), "/./missing/../leaf")
  assert_eq(fs_absolute("/missing/../leaf"), "/missing/../leaf")
}

///|
test "portable file lock tracks its owner" {
  let path = "portable-lock-test"
  vfs_put(path, b"")
  defer fileio_remove(path)
  let first = FileLock::open(path)
  defer first.close()
  let second = FileLock::open(path)
  defer second.close()
  assert_true(first.try_lock())
  assert_false(second.try_lock())
  first.unlock()
  assert_true(second.try_lock())
}

///|
fn memory_error(operation : () -> Unit raise) -> String raise {
  try {
    operation()
    fail("expected a memory error")
  } catch {
    @base.Exception::Exception(message) => message
    error => raise error
  }
}

///|
test "portable allocations are aligned, zeroed and independent" {
  let first = @sys.mem_alloc_zeroed(9L)
  defer @sys.mem_free(first)
  let second = @sys.mem_alloc_zeroed(4L)
  defer @sys.mem_free(second)
  assert_true(first > 0L)
  assert_eq(first % 8L, 0L)
  assert_eq(second % 8L, 0L)
  assert_true(second > first + 9L)
  let all = Bytes::make(9, 255)
  @sys.shm_read(first, 0, all, 9)
  assert_eq(all, Bytes::make(9, 0))
  @sys.shm_write(first + 3L, 2, b"\x01\x80\xff\x02", 4)
  @sys.shm_write(second, 0, b"abcd", 4)
  @sys.shm_read(first, 0, all, 9)
  assert_eq(all, b"\x00\x00\x00\x00\x00\x01\x80\xff\x02")
  let slice = Bytes::make(4, 255)
  @sys.shm_read(first + 4L, 1, slice, 3)
  assert_eq(slice, b"\x01\x80\xff\xff")
  @sys.shm_read(second, 0, slice, 4)
  assert_eq(slice, b"abcd")
  @sys.shm_write(first + 8L, 0, b"", 0)
  @sys.shm_read(first + 8L, 0, b"", 0)
}

///|
test "portable memory access rejects invalid ranges before copying" {
  let first = @sys.mem_alloc_zeroed(8L)
  defer @sys.mem_free(first)
  let second = @sys.mem_alloc_zeroed(8L)
  defer @sys.mem_free(second)
  let across = (second - first).to_int()
  let bytes = Bytes::make(across, 255)
  assert_eq(
    memory_error(() => @sys.shm_read(first + 7L, 0, bytes, 2)),
    "shared memory read failed: range exceeds the memory block",
  )
  assert_eq(
    memory_error(() => @sys.shm_write(first + 7L, 0, bytes, across)),
    "shared memory write failed: range exceeds the memory block",
  )
  assert_eq(
    memory_error(() => @sys.shm_read(first, 8, bytes, 0)),
    "shared memory read failed: unmapped address \{first + 8L}",
  )
  assert_eq(
    memory_error(() => @sys.shm_write(-1L, 0, bytes, 1)),
    "shared memory write failed: unmapped address -1",
  )
  assert_eq(
    memory_error(() => @sys.shm_read(9223372036854775807L, 1, bytes, 1)),
    "shared memory read failed: address overflow",
  )
  assert_eq(
    memory_error(() => @sys.shm_read(first, -1, bytes, 1)),
    "shared memory read failed: invalid offset or size",
  )
  assert_eq(
    memory_error(() => @sys.shm_write(first, 0, bytes, -1)),
    "shared memory write failed: invalid offset or size",
  )
  assert_eq(
    memory_error(() => @sys.shm_read(first, 0, bytes, across + 1)),
    "shared memory read failed: invalid offset or size",
  )
  assert_eq(bytes, Bytes::make(across, 255))
  @sys.shm_read(first + 7L, 0, bytes, 1)
  assert_eq(bytes[0], b'\x00')
  @sys.shm_read(second, 0, bytes, 1)
  assert_eq(bytes[0], b'\x00')
}

///|
test "portable memory release invalidates the address" {
  let first = @sys.mem_alloc_zeroed(8L)
  defer (@sys.mem_free(first) catch { _ => () })
  assert_eq(
    memory_error(() => @sys.mem_free(first + 1L)),
    "Freeing memory at \{first + 1L} failed: invalid allocation address",
  )
  @sys.mem_free(first)
  @sys.mem_free(0L)
  let next = @sys.mem_alloc_zeroed(8L)
  defer @sys.mem_free(next)
  assert_true(next != first)
  let buffer = Bytes::make(1, 0)
  assert_eq(
    memory_error(() => @sys.shm_read(first, 0, buffer, 1)),
    "shared memory read failed: unmapped address \{first}",
  )
  assert_eq(
    memory_error(() => @sys.shm_write(first, 0, buffer, 1)),
    "shared memory write failed: unmapped address \{first}",
  )
  assert_eq(
    memory_error(() => @sys.mem_free(first)),
    "Freeing memory at \{first} failed: invalid allocation address",
  )
}

///|
test "portable memory allocation checks size and supports empty blocks" {
  assert_eq(
    memory_error(() => ignore(@sys.mem_alloc_zeroed(-1L))),
    "Allocating -1 bytes failed: size is negative",
  )
  assert_eq(
    memory_error(() => ignore(@sys.mem_alloc_zeroed(2147483648L))),
    "Allocating 2147483648 bytes failed: size exceeds Int array length",
  )
  let empty = @sys.mem_alloc_zeroed(0L)
  defer @sys.mem_free(empty)
  assert_true(empty > 0L)
  assert_eq(empty % 8L, 0L)
  assert_eq(
    memory_error(() => @sys.shm_read(empty, 0, b"", 0)),
    "shared memory read failed: unmapped address \{empty}",
  )
}

///|
test "portable read-only file mappings keep a copy of VFS bytes" {
  let path = "portable-mapped-file"
  defer ignore(@sys.vfs_remove(path))
  @sys.vfs_put(path, b"")
  assert_eq(@sys.mmap_file_readonly(path), (0L, 0L))
  @sys.munmap_file(0L, 0L)
  let contents = b"mapped\x00bytes\xff"
  @sys.vfs_put(path, contents)
  let (address, length) = @sys.mmap_file_readonly(path)
  defer (@sys.munmap_file(address, length) catch { _ => () })
  assert_true(address > 0L)
  assert_eq(length, contents.length().to_int64())
  @sys.vfs_put(path, b"changed")
  assert_eq(
    memory_error(() => @sys.munmap_file(address, 1L)),
    "Unmapping 1 bytes failed: errno 22",
  )
  assert_eq(
    memory_error(() => @sys.shm_write(address, 0, b"x", 1)),
    "shared memory write failed: read-only memory block",
  )
  assert_true(@sys.vfs_remove(path))
  let bytes = Bytes::make(length.to_int(), 0)
  @sys.shm_read(address, 0, bytes, bytes.length())
  assert_eq(bytes, contents)
  assert_eq(
    memory_error(() => ignore(@sys.mmap_file_readonly(path))),
    "File \{path} mapping failed: errno 2",
  )
  @sys.munmap_file(address, length)
  assert_eq(
    memory_error(() => @sys.shm_read(address, 0, bytes, 1)),
    "shared memory read failed: unmapped address \{address}",
  )
}
