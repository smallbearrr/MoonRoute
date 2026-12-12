// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/storage/storage.cpp

///|
let held_file_locks : Map[String, FileLock] = {}

///|
fn file_lock_open(path : String) -> Int32 raise {
  fileio_open(path, false, false, false, false, false)
}

///|
fn file_lock_try(lock : FileLock) -> Bool {
  match held_file_locks.get(lock.path) {
    Some(owner) => physical_equal(owner, lock)
    None => {
      held_file_locks[lock.path] = lock
      true
    }
  }
}

///|
fn file_lock_wait(lock : FileLock) -> Unit raise {
  if !file_lock_try(lock) {
    // The sole execution thread cannot release the competing lock while waiting.
    raise @base.exception("lock file is busy: \{lock.path}")
  }
}

///|
fn file_lock_unlock(lock : FileLock) -> Unit {
  if held_file_locks.get(lock.path) is Some(owner) &&
    physical_equal(owner, lock) {
    held_file_locks.remove(lock.path)
  }
}

///|
fn file_lock_close(lock : FileLock, descriptor : Int32) -> Unit raise {
  file_lock_unlock(lock)
  fileio_close(descriptor)
}
