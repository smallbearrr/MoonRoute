// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/storage/storage.cpp

///|
/// A whole-file advisory write lock. The file must already exist.
pub struct FileLock {
  priv path : String
  priv mut descriptor : Int32
}

///|
pub fn FileLock::open(path : String) -> FileLock raise {
  guard !path.contains_code_unit(0) else {
    raise @base.exception("cannot open a lock file containing a NUL character")
  }
  { path, descriptor: file_lock_open(path), }
}

///|
fn FileLock::ensure_open(self : FileLock) -> Unit raise {
  if self.descriptor < 0 {
    raise @base.exception("lock file is closed: \{self.path}")
  }
}

///|
pub fn FileLock::try_lock(self : FileLock) -> Bool raise {
  self.ensure_open()
  file_lock_try(self)
}

///|
pub fn FileLock::lock(self : FileLock) -> Unit raise {
  self.ensure_open()
  file_lock_wait(self)
}

///|
pub fn FileLock::unlock(self : FileLock) -> Unit raise {
  self.ensure_open()
  file_lock_unlock(self)
}

///|
/// Releases any held lock and closes the descriptor.
pub fn FileLock::close(self : FileLock) -> Unit raise {
  if self.descriptor >= 0 {
    let descriptor = self.descriptor
    self.descriptor = -1
    file_lock_close(self, descriptor)
  }
}
