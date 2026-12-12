// MoonRoute infrastructure, no OSRM source.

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
