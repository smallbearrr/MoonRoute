///|
#borrow(path)
extern "c" fn fileio_open_ffi(
  path : Bytes,
  access : Int32,
  create : Int32,
  truncate : Int32,
  exclusive : Int32,
  sync : Int32,
) -> Int32 = "moonroute_fileio_open"

///|
#borrow(bytes)
extern "c" fn fileio_read_ffi(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 = "moonroute_fileio_read"

///|
#borrow(bytes)
extern "c" fn fileio_write_ffi(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 = "moonroute_fileio_write"

///|
extern "c" fn fileio_seek_ffi(descriptor : Int32, offset : Int64) -> Int64 = "moonroute_fileio_seek"

///|
extern "c" fn fileio_close_ffi(descriptor : Int32) -> Int32 = "moonroute_fileio_close"

///|
#borrow(path)
extern "c" fn fileio_remove_ffi(path : Bytes) -> Int32 = "moonroute_fileio_remove"

///|
extern "c" fn fileio_set_cache_ffi(
  descriptor : Int32,
  setting : Int32,
  value : Int32,
) -> Int32 = "moonroute_fileio_set_cache"

///|
extern "c" fn fileio_platform_ffi() -> Int32 = "moonroute_fileio_platform"

///|
#derive(Eq, Compare)
pub(all) enum FileIOPlatform {
  OtherPlatform
  Linux
  MacOS
  FreeBSD
  Windows
}

///|
pub fn fileio_platform() -> FileIOPlatform {
  match fileio_platform_ffi() {
    1 => Linux
    2 => MacOS
    3 => FreeBSD
    4 => Windows
    _ => OtherPlatform
  }
}

///|
pub fn fileio_open(
  path : String,
  write_only : Bool,
  create : Bool,
  truncate : Bool,
  exclusive : Bool,
  sync : Bool,
) -> Int32 raise {
  let encoded = @utf8.encode(path)
  let nul_terminated = encoded + Bytes::make(1, 0)
  let descriptor = fileio_open_ffi(
    nul_terminated,
    if write_only {
      1
    } else {
      0
    },
    if create {
      1
    } else {
      0
    },
    if truncate {
      1
    } else {
      0
    },
    if exclusive {
      1
    } else {
      0
    },
    if sync {
      1
    } else {
      0
    },
  )
  if descriptor < 0 {
    raise @base.exception("open failed with errno \{(-descriptor).to_string()}")
  }
  descriptor
}

///|
pub fn fileio_read(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 raise {
  let result = fileio_read_ffi(descriptor, bytes, length)
  if result < 0 {
    raise @base.exception("read failed with errno \{(-result).to_string()}")
  }
  result
}

///|
pub fn fileio_write(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 raise {
  let result = fileio_write_ffi(descriptor, bytes, length)
  if result < 0 {
    raise @base.exception("write failed with errno \{(-result).to_string()}")
  }
  result
}

///|
pub fn fileio_seek(descriptor : Int32, offset : Int64) -> Int64 raise {
  let result = fileio_seek_ffi(descriptor, offset)
  if result < 0 {
    raise @base.exception("seek failed with errno \{(-result).to_string()}")
  }
  result
}

///|
pub fn fileio_close(descriptor : Int32) -> Unit raise {
  let result = fileio_close_ffi(descriptor)
  if result < 0 {
    raise @base.exception("close failed with errno \{(-result).to_string()}")
  }
}

///|
pub fn fileio_remove(path : String) -> Unit raise {
  let encoded = @utf8.encode(path)
  let nul_terminated = encoded + Bytes::make(1, 0)
  let result = fileio_remove_ffi(nul_terminated)
  if result < 0 {
    raise @base.exception("remove failed with errno \{(-result).to_string()}")
  }
}

///|
pub fn fileio_set_cache(
  descriptor : Int32,
  setting : Int32,
  value : Int32,
) -> Unit raise {
  let result = fileio_set_cache_ffi(descriptor, setting, value)
  if result < 0 {
    raise @base.exception("fcntl failed with errno \{(-result).to_string()}")
  }
}

///|
pub const FILEIO_CACHE_NOCACHE : Int32 = 1

///|
pub const FILEIO_CACHE_RDAHEAD : Int32 = 2
