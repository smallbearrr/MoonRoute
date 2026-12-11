// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/shared_memory.hpp, src/storage/shared_memory.cpp

///|
pub type ProjID = UInt16

///|
pub struct SharedMemory {
  priv address : Int64
  priv length : Int64
  priv identifier : Int32
}

///|
fn lock_file_path(project_id : UInt16) -> String raise {
  get_lock_dir() + "/osrm-\{project_id}.lock"
}

///|
fn ensure_lock_file(path : String) -> Unit raise {
  let descriptor = @sys.fileio_open(path, true, true, false, false, false)
  @sys.fileio_close(descriptor)
}

///|
fn open_shared_memory(project_id : UInt16, size : UInt64) -> SharedMemory raise {
  let path = lock_file_path(project_id)
  let key = @sys.sysv_key(path, project_id)
  let create = size > 0UL
  let identifier = @sys.sysv_shmget(key, size.to_int64(), create)
  if create {
    let _ = @sys.sysv_shm_lock(identifier)
  }
  let address = @sys.sysv_shmat(identifier, !create)
  errdefer (@sys.sysv_shmdt(address) catch { _ => () })
  let (actual_size, _) = @sys.sysv_shm_stat(identifier)
  { address, length: actual_size, identifier, }
}

///|
pub fn SharedMemory::new(
  project_id : UInt16,
  size~ : UInt64 = 0UL,
) -> SharedMemory raise {
  open_shared_memory(project_id, size)
}

///|
pub fn SharedMemory::ptr(self : SharedMemory) -> Int64 {
  self.address
}

///|
pub fn SharedMemory::size(self : SharedMemory) -> UInt64 {
  self.length.to_uint64()
}

///|
pub fn SharedMemory::close(self : SharedMemory) -> Unit raise {
  @sys.sysv_shmdt(self.address)
}

///|
pub fn get_lock_dir(linux_candidate~ : String? = None) -> String raise {
  let candidate = linux_candidate.unwrap_or("/dev/shm/osrm-\{@sys.fs_getuid()}")
  get_lock_dir_with_linux_candidate(candidate)
}

///|
fn get_lock_dir_with_linux_candidate(linux_candidate : String) -> String raise {
  if @sys.fs_getenv("SHM_LOCK_DIR") is Some(path) {
    if try_lock_dir(path) {
      return path
    }
    raise @base.exception("SHM_LOCK_DIR directory is not usable: \{path}")
  }
  if @sys.fileio_platform() == @sys.FileIOPlatform::Linux &&
    try_lock_dir(linux_candidate) {
    return linux_candidate
  }
  if @sys.fs_getenv("HOME") is Some(home) {
    let fallback = home + "/.osrm"
    if try_lock_dir(fallback) {
      return fallback
    }
  }
  raise @base.exception(
    "Could not determine a shared memory lock directory. Set SHM_LOCK_DIR to a writable directory.",
  )
}

///|
fn try_lock_dir(path : String) -> Bool {
  let components = path.split("/")
  let mut current = if path.has_prefix("/") { "/" } else { "" }
  for component in components {
    if component != "" {
      let component = component.to_string()
      current = if current == "/" {
        current + component
      } else if current == "" {
        component
      } else {
        current + "/" + component
      }
      let result = @sys.fs_mkdir(current)
      if result < 0 {
        if result != -17 ||
          !(@sys.fs_is_directory(current) catch { _ => false }) {
          return false
        }
      }
    }
  }
  @sys.fs_is_directory(path) catch {
    _ => false
  }
}

///|
pub fn make_shared_memory(
  project_id : UInt16,
  size~ : UInt64 = 0UL,
) -> SharedMemory raise {
  let path = lock_file_path(project_id)
  let status = @sys.fs_path_status(path)
  if status == -2 {
    if size == 0UL {
      raise @base.exception("Lock file does not exist, exiting.")
    }
    ensure_lock_file(path)
  } else if status < 0 {
    raise @base.exception("Lock file query failed with errno \{(-status)}")
  }
  open_shared_memory(project_id, size)
}

///|
pub fn region_exists(project_id : UInt16) -> Bool {
  region_exists_result(project_id) catch {
    _ => false
  }
}

///|
fn region_exists_result(project_id : UInt16) -> Bool raise {
  let path = lock_file_path(project_id)
  let key = @sys.sysv_key(path, project_id)
  let _ = @sys.sysv_shmget(key, 0L, false)
  true
}

///|
pub fn remove(project_id : UInt16) -> Bool raise {
  let path = lock_file_path(project_id)
  let key = @sys.sysv_key(path, project_id)
  let identifier = @sys.sysv_shmget(key, 0L, false)
  @sys.sysv_shm_remove(identifier)
}

///|
pub fn wait_for_detach(project_id : UInt16, timeout : Int32) -> Unit raise {
  let identifier = try {
    let path = lock_file_path(project_id)
    let key = @sys.sysv_key(path, project_id)
    @sys.sysv_shmget(key, 0L, false)
  } catch {
    _ => return
  }
  let mut remaining = timeout
  while true {
    let (_, attached, status) = @sys.sysv_shm_stat_result(identifier)
    if status < 0 {
      if status == -22 || status == -43 {
        break
      }
      raise @base.exception("Error while waiting for clients")
    }
    if attached == 0L {
      break
    }
    remaining -= 1
    if remaining < 0 {
      break
    }
    @sys.sleep_millis(1)
  }
}
