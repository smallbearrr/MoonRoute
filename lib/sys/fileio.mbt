///|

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
/// Returns OtherPlatform on targets without a native host platform.
pub fn fileio_platform() -> FileIOPlatform {
  fileio_platform_impl()
}

///|
/// Opens at offset zero. To append, seek to the current file size before writing.
pub fn fileio_open(
  path : String,
  write_only : Bool,
  create : Bool,
  truncate : Bool,
  exclusive : Bool,
  sync : Bool,
) -> Int32 raise {
  fileio_open_impl(path, write_only, create, truncate, exclusive, sync)
}

///|
/// Reads into a writable buffer allocated by the caller, such as `Bytes::make`.
pub fn fileio_read(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 raise {
  fileio_read_impl(descriptor, bytes, length)
}

///|
pub fn fileio_write(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 raise {
  fileio_write_impl(descriptor, bytes, length)
}

///|
/// Flushes buffered standard output before a command waits for input.
pub fn flush_stdout() -> Unit {
  flush_stdout_impl()
}

///|
pub fn fileio_seek(descriptor : Int32, offset : Int64) -> Int64 raise {
  fileio_seek_impl(descriptor, offset)
}

///|
pub fn fileio_close(descriptor : Int32) -> Unit raise {
  fileio_close_impl(descriptor)
}

///|
pub fn fileio_remove(path : String) -> Unit raise {
  fileio_remove_impl(path)
}

///|
/// Applies a cache hint. The portable backend accepts any valid descriptor
/// and performs no cache operation.
pub fn fileio_set_cache(
  descriptor : Int32,
  setting : Int32,
  value : Int32,
) -> Unit raise {
  fileio_set_cache_impl(descriptor, setting, value)
}

///|
pub const FILEIO_CACHE_NOCACHE : Int32 = 1

///|
pub const FILEIO_CACHE_RDAHEAD : Int32 = 2
