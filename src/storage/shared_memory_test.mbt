// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/storage/shared_memory.cpp

///|
fn with_lock_test_env(
  shm_dir : String,
  home : String,
  action : () -> Unit raise,
) -> Unit raise {
  let old_shm = @sys.fs_getenv("SHM_LOCK_DIR")
  let old_home = @sys.fs_getenv("HOME")
  defer {
    @sys.fs_setenv("SHM_LOCK_DIR", old_shm)
    @sys.fs_setenv("HOME", old_home)
  }
  @sys.fs_setenv("SHM_LOCK_DIR", Some(shm_dir))
  @sys.fs_setenv("HOME", Some(home))
  action()
}

///|
test "unit_tests/storage/shared_memory.cpp::shared_memory/get_lock_dir_respects_shm_lock_dir_env" {
  let temp = "src/storage/.test-lock-dir-env"
  with_lock_test_env(temp, "src/storage/.test-lock-dir-home", fn() raise {
    assert_eq(get_lock_dir(), temp)
    assert_true(@sys.fs_is_directory(temp))
    let _ = @sys.fs_rmdir(temp)
  })
}

///|
test "unit_tests/storage/shared_memory.cpp::shared_memory/get_lock_dir_shm_lock_dir_takes_priority" {
  let temp = "src/storage/.test-lock-dir-priority"
  with_lock_test_env(temp, "src/storage/.test-lock-dir-home-priority", fn() raise {
    assert_eq(get_lock_dir(), temp)
    assert_eq(@sys.fs_rmdir(temp), 0)
  })
}

///|
test "unit_tests/storage/shared_memory.cpp::shared_memory/get_lock_dir_uses_dev_shm_on_linux" {
  let temp = "src/storage/.test-lock-dir-linux"
  with_lock_test_env(
    "src/storage/.test-unused-shm-lock-dir",
    "src/storage/.test-unused-home",
    fn() raise {
      @sys.fs_setenv("SHM_LOCK_DIR", None)
      let candidate = temp + "/osrm-" + @sys.fs_getuid().to_string()
      assert_eq(get_lock_dir(linux_candidate=Some(candidate)), candidate)
      assert_true(@sys.fs_is_directory(candidate))
      assert_eq(@sys.fs_rmdir(candidate), 0)
      assert_eq(@sys.fs_rmdir(temp), 0)
    },
  )
}

///|
test "unit_tests/storage/shared_memory.cpp::shared_memory/get_lock_dir_uses_home_as_fallback" {
  let home = "src/storage/.test-lock-dir-home-fallback"
  let shm_file = "src/storage/.test-lock-dir-not-directory"
  with_lock_test_env("src/storage/.test-unused-shm-lock-dir", home, fn() raise {
    @sys.fs_setenv("SHM_LOCK_DIR", None)
    let descriptor = @sys.fileio_open(shm_file, true, true, true, false, false)
    @sys.fileio_close(descriptor)
    let result = get_lock_dir(linux_candidate=Some(shm_file))
    assert_eq(result, home + "/.osrm")
    assert_true(@sys.fs_is_directory(result))
    @sys.fileio_remove(shm_file)
    assert_eq(@sys.fs_rmdir(result), 0)
    assert_eq(@sys.fs_rmdir(home), 0)
  })
}

///|
test "shared_memory/remove_raises_when_segment_does_not_exist" {
  let directory = "src/storage/.test-remove-missing"
  let old_shm = @sys.fs_getenv("SHM_LOCK_DIR")
  defer @sys.fs_setenv("SHM_LOCK_DIR", old_shm)
  @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))
  assert_eq(get_lock_dir(), directory)
  let lock_path = directory + "/osrm-60001.lock"
  let descriptor = @sys.fileio_open(lock_path, true, true, true, false, false)
  @sys.fileio_close(descriptor)
  let raised = try {
    let _ = remove(60001)
    false
  } catch {
    _ => true
  }
  assert_true(raised)
  @sys.fileio_remove(lock_path)
  assert_eq(@sys.fs_rmdir(directory), 0)
}

///|
test "shared_memory/remove_returns_true_when_segment_exists" {
  let directory = "src/storage/.test-remove-created"
  let old_shm = @sys.fs_getenv("SHM_LOCK_DIR")
  defer @sys.fs_setenv("SHM_LOCK_DIR", old_shm)
  @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))
  let shared = make_shared_memory(60002, size=16UL) catch {
    @base.Exception(message) => fail(message)
    err => raise err
  }
  shared.close()
  assert_true(region_exists(60002))
  assert_true(remove(60002))
  assert_true(!region_exists(60002))
  @sys.fileio_remove(directory + "/osrm-60002.lock")
  assert_eq(@sys.fs_rmdir(directory), 0)
}

///|
test "shared_memory/open_or_create_rejects_existing_segment_smaller_than_requested" {
  let directory = "src/storage/.test-create-size-mismatch"
  let project_id : UInt16 = 60003
  let lock_path = directory + "/osrm-60003.lock"
  let old_shm = @sys.fs_getenv("SHM_LOCK_DIR")
  defer {
    if region_exists(project_id) {
      let _ = remove(project_id) catch { _ => false }
    }
    let _ = @sys.fileio_remove(lock_path)
    let _ = @sys.fs_rmdir(directory)
    @sys.fs_setenv("SHM_LOCK_DIR", old_shm)
  }
  @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))

  let small_segment = make_shared_memory(project_id, size=8UL) catch {
    @base.Exception(message) => fail(message)
    err => raise err
  }
  small_segment.close()

  let rejected = try {
    let larger_request = make_shared_memory(project_id, size=16UL)
    larger_request.close()
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}
