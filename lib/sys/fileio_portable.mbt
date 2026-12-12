// MoonRoute infrastructure, no OSRM source.

///|
priv struct VfsDescriptor {
  file : VfsFile?
  mut position : Int64
  writable : Bool
}

///|
let fileio_descriptors : Map[Int32, VfsDescriptor] = Map([])

///|
// The read API borrows a writable buffer. Use the same representation
// conversion as core's FixedArray::blit_from_bytes.
fn read_buffer_as_array(bytes : Bytes) -> FixedArray[Byte] = "%identity"

///|
fn fileio_platform_impl() -> FileIOPlatform {
  OtherPlatform
}

///|
fn fileio_open_impl(
  path : String,
  write_only : Bool,
  create : Bool,
  truncate : Bool,
  exclusive : Bool,
  _sync : Bool,
) -> Int32 raise {
  let file = match vfs_files.get(path) {
    Some(file) => {
      if create && exclusive {
        raise @base.exception("open failed with errno 17")
      }
      if truncate {
        file.data = b""
      }
      Some(file)
    }
    None if vfs_parent_is_file(path) =>
      raise @base.exception("open failed with errno 20")
    None if vfs_is_directory(path) => {
      if create && exclusive {
        raise @base.exception("open failed with errno 17")
      }
      if write_only || create || truncate {
        raise @base.exception("open failed with errno 21")
      }
      None
    }
    None => {
      if !create || path == "" || !vfs_has_directory_parent(path) {
        raise @base.exception("open failed with errno 2")
      }
      let file = VfsFile::{ data: b"", }
      vfs_files[path] = file
      Some(file)
    }
  }
  let mut descriptor = 3
  while fileio_descriptors.contains(descriptor) {
    descriptor += 1
  }
  fileio_descriptors[descriptor] = { file, position: 0L, writable: write_only, }
  descriptor
}

///|
fn fileio_read_impl(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 raise {
  let file = match fileio_descriptors.get(descriptor) {
    Some(file) => file
    None => raise @base.exception("read failed with errno 9")
  }
  if file.writable {
    raise @base.exception("read failed with errno 9")
  }
  let contents = match file.file {
    Some(entry) => entry.data
    None => raise @base.exception("read failed with errno 21")
  }
  if length < 0L || length > bytes.length().to_int64() {
    raise @base.exception("read failed with errno 22")
  }
  let count = length.min((contents.length().to_int64() - file.position).max(0L))
  if count > 0L {
    read_buffer_as_array(bytes).blit_from_bytes(
      0,
      contents,
      file.position.to_int(),
      count.to_int(),
    )
  }
  file.position += count
  count
}

///|
fn fileio_write_impl(
  descriptor : Int32,
  bytes : Bytes,
  length : Int64,
) -> Int64 raise {
  let file = match fileio_descriptors.get(descriptor) {
    Some(file) => file
    None => raise @base.exception("write failed with errno 9")
  }
  if !file.writable {
    raise @base.exception("write failed with errno 9")
  }
  guard file.file is Some(entry) else {
    raise @base.exception("write failed with errno 9")
  }
  if length < 0L || length > bytes.length().to_int64() {
    raise @base.exception("write failed with errno 22")
  }
  if length == 0L {
    return 0L
  }
  if file.position > 2147483647L - length {
    raise @base.exception("write failed with errno 27")
  }
  let contents = entry.data
  let count = length.to_int()
  let position = file.position.to_int()
  let size = (position + count).max(contents.length())
  entry.data = Bytes::makei(size, index => {
    if index >= position && index < position + count {
      bytes[index - position]
    } else if index < contents.length() {
      contents[index]
    } else {
      b'\x00'
    }
  })
  file.position += length
  length
}

///|
fn fileio_seek_impl(descriptor : Int32, offset : Int64) -> Int64 raise {
  let file = match fileio_descriptors.get(descriptor) {
    Some(file) => file
    None => raise @base.exception("seek failed with errno 9")
  }
  if offset < 0L {
    raise @base.exception("seek failed with errno 22")
  }
  file.position = offset
  offset
}

///|
fn fileio_close_impl(descriptor : Int32) -> Unit raise {
  if !fileio_descriptors.contains(descriptor) {
    raise @base.exception("close failed with errno 9")
  }
  fileio_descriptors.remove(descriptor)
}

///|
fn fileio_remove_impl(path : String) -> Unit raise {
  if !vfs_remove(path) {
    let error = if vfs_parent_is_file(path) {
      20
    } else if vfs_is_directory(path) {
      21
    } else {
      2
    }
    raise @base.exception("remove failed with errno \{error}")
  }
}

///|
fn fileio_set_cache_impl(
  descriptor : Int32,
  _setting : Int32,
  _value : Int32,
) -> Unit raise {
  if !fileio_descriptors.contains(descriptor) {
    raise @base.exception("fcntl failed with errno 9")
  }
}

///|
fn flush_stdout_impl() -> Unit {

}
