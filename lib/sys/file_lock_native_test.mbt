// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/storage/storage.cpp

///|
test "absolute path preserves relative components and existing absolute paths" {
  let directory = @sys.fs_realpath(".")
  let prefix = if directory.has_suffix("/") {
    directory
  } else {
    directory + "/"
  }
  assert_eq(@sys.fs_absolute("./missing/../leaf"), prefix + "./missing/../leaf")
  assert_eq(
    @sys.fs_absolute(prefix + "missing/../leaf"),
    prefix + "missing/../leaf",
  )
}

///|
async test "file lock excludes a child process until released" {
  let directory = "lib/sys/.test-file-lock-\{@sys.shm_process_id()}"
  @fs.mkdir(directory)
  defer @fs.remove(directory, recursive=true)
  let path = directory + "/lock"
  let missing = Some(@sys.FileLock::open(path)) catch { _ => None }
  assert_true(missing is None)
  @fs.write_text(path, "")
  let lock = @sys.FileLock::open(path)
  defer (lock.close() catch { _ => () })
  let script =
    #|import fcntl, sys
    #|with open(sys.argv[1], "r+b") as lock:
    #|    fcntl.lockf(lock, fcntl.LOCK_EX)
    #|    print("ready", flush=True)
    #|    sys.stdin.read()
  let child = @process.spawn_orphan(
    "python3",
    ["-c", script, path],
    stdin=FeedFromParent,
    stdout=Collect,
  )
  defer child.close()
  assert_eq(child.stdout.read_exactly(6), b"ready\x0a")
  assert_false(lock.try_lock())
  child.stdin.close()
  assert_eq(child.wait(), 0)
  assert_true(lock.try_lock())
  assert_eq(try_child_file_lock(path), 3)
  lock.unlock()
  assert_eq(try_child_file_lock(path), 0)
  lock.lock()
  assert_eq(try_child_file_lock(path), 3)
  lock.close()
  assert_eq(try_child_file_lock(path), 0)
}

///|
async fn try_child_file_lock(path : String) -> Int32 {
  let script =
    #|import fcntl, sys
    #|with open(sys.argv[1], "r+b") as lock:
    #|    try:
    #|        fcntl.lockf(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    #|    except BlockingIOError:
    #|        sys.exit(3)
  @process.run("python3", ["-c", script, path], accepted_exit_code=code => {
    code == 0 || code == 3
  }).exit_code
}

///|
test "shared mutex try-lock reports contention and can reacquire" {
  check_shared_mutex_trylock() catch {
    @base.Exception::Exception(message) => fail(message)
    error => raise error
  }
}

///|
fn check_shared_mutex_trylock() -> Unit raise {
  let length = @sys.shm_sync_size().to_int64()
  // IPC_PRIVATE gives each test its own process-shared segment.
  let identifier = @sys.sysv_shmget(0, length, true)
  defer (ignore(@sys.sysv_shm_remove(identifier)) catch { _ => () })
  let mutex = @sys.sysv_shmat(identifier, false)
  defer (@sys.sysv_shmdt(mutex) catch { _ => () })
  @sys.shm_mutex_init(mutex)
  @sys.shm_mutex_lock(mutex)
  assert_false(@sys.shm_mutex_trylock(mutex))
  @sys.shm_mutex_unlock(mutex)
  assert_true(@sys.shm_mutex_trylock(mutex))
  @sys.shm_mutex_unlock(mutex)
}

///|
test "requesting a process RAM lock succeeds or raises an errno error" {
  @sys.mlockall_current_future() catch {
    @base.Exception::Exception(message) =>
      assert_true(message.has_prefix("mlockall failed with errno "))
    error => raise error
  }
}
