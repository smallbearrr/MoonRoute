// MoonRoute infrastructure, no OSRM source.

///|
#borrow(path, key)
extern "c" fn sysv_ftok_ffi(
  path : Bytes,
  project_id : Int32,
  key : FixedArray[Int32],
) -> Int32 = "moonroute_sysv_ftok"

///|
extern "c" fn sysv_shmget_ffi(
  key : Int32,
  size : Int64,
  create : Int32,
) -> Int32 = "moonroute_sysv_shmget"

///|
extern "c" fn sysv_shmat_ffi(identifier : Int32, read_only : Int32) -> Int64 = "moonroute_sysv_shmat"

///|
extern "c" fn sysv_shmdt_ffi(address : Int64) -> Int32 = "moonroute_sysv_shmdt"

///|
#borrow(result)
extern "c" fn sysv_shm_stat_ffi(
  identifier : Int32,
  result : FixedArray[Int64],
) -> Int32 = "moonroute_sysv_shm_stat"

///|
extern "c" fn sysv_shm_remove_ffi(identifier : Int32) -> Int32 = "moonroute_sysv_shm_remove"

///|
extern "c" fn sysv_shm_lock_ffi(identifier : Int32) -> Int32 = "moonroute_sysv_shm_lock"

///|
extern "c" fn sysv_sleep_millis_ffi(milliseconds : Int32) -> Unit = "moonroute_sysv_sleep_millis"

///|
fn sysv_key_impl(path : String, project_id : UInt16) -> Int32 raise {
  let encoded = @utf8.encode(path) + Bytes::make(1, 0)
  let key = FixedArray::make(1, 0)
  let status = sysv_ftok_ffi(encoded, project_id.to_int(), key)
  if status < 0 {
    raise @base.exception("ftok failed with errno \{(-status)}")
  }
  key[0]
}

///|
fn sysv_shmget_impl(key : Int32, size : Int64, create : Bool) -> Int32 raise {
  let requested_size = if create { size } else { 1L }
  let identifier = sysv_shmget_ffi(
    key,
    requested_size,
    if create {
      1
    } else {
      0
    },
  )
  if identifier < 0 {
    raise @base.exception("shmget failed with errno \{(-identifier)}")
  }
  identifier
}

///|
fn sysv_shmat_impl(identifier : Int32, read_only : Bool) -> Int64 raise {
  let address = sysv_shmat_ffi(identifier, if read_only { 1 } else { 0 })
  if address == 0L {
    raise @base.exception("shmat failed")
  }
  address
}

///|
fn sysv_shmdt_impl(address : Int64) -> Unit raise {
  let result = sysv_shmdt_ffi(address)
  if result < 0 {
    raise @base.exception("shmdt failed with errno \{(-result)}")
  }
}

///|
fn sysv_shm_stat_impl(identifier : Int32) -> (Int64, Int64) raise {
  let (size, attachments, status) = sysv_shm_stat_result(identifier)
  if status < 0 {
    raise @base.exception("shmctl IPC_STAT failed with errno \{(-status)}")
  }
  (size, attachments)
}

///|
fn sysv_shm_stat_result_impl(identifier : Int32) -> (Int64, Int64, Int32) {
  let result = FixedArray::make(2, 0L)
  let status = sysv_shm_stat_ffi(identifier, result)
  (result[0], result[1], status)
}

///|
fn sysv_shm_remove_impl(identifier : Int32) -> Bool {
  sysv_shm_remove_ffi(identifier) == 0
}

///|
fn sysv_shm_lock_impl(identifier : Int32) -> Int32 {
  sysv_shm_lock_ffi(identifier)
}

///|
fn sleep_millis_impl(milliseconds : Int32) -> Unit {
  sysv_sleep_millis_ffi(milliseconds)
}
