// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/mmap_file.hpp

///|
/// A codec for one element of a fixed-width file format.
pub(open) trait Bytewise {
  fn byte_width() -> Int32
  fn to_bytes(Self) -> Bytes
  fn from_bytes(BytesView) -> Self raise
}

///|
fn bytes_to_u64(bytes : BytesView) -> UInt64 {
  let mut value = 0UL
  for i, byte in bytes {
    value = value | (byte.to_uint64() << (i * 8))
  }
  value
}

///|
fn u64_to_bytes(value : UInt64, size : Int32) -> Bytes {
  let out = []
  for i in 0..<size {
    out.push(((value >> (i * 8)) & 255UL).to_byte())
  }
  Bytes::from_array(out[:])
}

///|
pub impl Bytewise for Byte with fn byte_width() {
  1
}

///|
pub impl Bytewise for Byte with fn to_bytes(value) {
  Bytes::from_array([value])
}

///|
pub impl Bytewise for Byte with fn from_bytes(bytes) {
  if bytes.length() != 1 {
    raise @base.exception("invalid byte width")
  }
  bytes[0]
}

///|
pub impl Bytewise for Bool with fn byte_width() {
  1
}

///|
pub impl Bytewise for Bool with fn to_bytes(value) {
  Bytes::from_array([if value { 1 } else { 0 }])
}

///|
pub impl Bytewise for Bool with fn from_bytes(bytes) {
  if bytes.length() != 1 {
    raise @base.exception("invalid bool width")
  }
  bytes[0] != 0
}

///|
pub impl Bytewise for UInt16 with fn byte_width() {
  2
}

///|
pub impl Bytewise for UInt16 with fn to_bytes(value) {
  u64_to_bytes(value.to_uint64(), 2)
}

///|
pub impl Bytewise for UInt16 with fn from_bytes(bytes) {
  if bytes.length() != 2 {
    raise @base.exception("invalid uint16 width")
  }
  bytes_to_u64(bytes).to_uint16()
}

///|
pub impl Bytewise for Int16 with fn byte_width() {
  2
}

///|
pub impl Bytewise for Int16 with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint16().to_uint64(), 2)
}

///|
pub impl Bytewise for Int16 with fn from_bytes(bytes) {
  if bytes.length() != 2 {
    raise @base.exception("invalid int16 width")
  }
  Int16::reinterpret_from_uint16(bytes_to_u64(bytes).to_uint16())
}

///|
pub impl Bytewise for UInt32 with fn byte_width() {
  4
}

///|
pub impl Bytewise for UInt32 with fn to_bytes(value) {
  u64_to_bytes(value.to_uint64(), 4)
}

///|
pub impl Bytewise for UInt32 with fn from_bytes(bytes) {
  if bytes.length() != 4 {
    raise @base.exception("invalid uint32 width")
  }
  bytes_to_u64(bytes).to_uint()
}

///|
pub impl Bytewise for UInt64 with fn byte_width() {
  8
}

///|
pub impl Bytewise for UInt64 with fn to_bytes(value) {
  u64_to_bytes(value, 8)
}

///|
pub impl Bytewise for UInt64 with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid uint64 width")
  }
  bytes_to_u64(bytes)
}

///|
pub impl Bytewise for Int32 with fn byte_width() {
  4
}

///|
pub impl Bytewise for Int32 with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint().to_uint64(), 4)
}

///|
pub impl Bytewise for Int32 with fn from_bytes(bytes) {
  if bytes.length() != 4 {
    raise @base.exception("invalid int32 width")
  }
  bytes_to_u64(bytes).to_uint().reinterpret_as_int()
}

///|
pub impl Bytewise for Int64 with fn byte_width() {
  8
}

///|
pub impl Bytewise for Int64 with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint64(), 8)
}

///|
pub impl Bytewise for Int64 with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid int64 width")
  }
  bytes_to_u64(bytes).reinterpret_as_int64()
}

///|
pub impl Bytewise for Float with fn byte_width() {
  4
}

///|
pub impl Bytewise for Float with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint().to_uint64(), 4)
}

///|
pub impl Bytewise for Float with fn from_bytes(bytes) {
  if bytes.length() != 4 {
    raise @base.exception("invalid float width")
  }
  Float::reinterpret_from_uint(bytes_to_u64(bytes).to_uint())
}

///|
pub impl Bytewise for Double with fn byte_width() {
  8
}

///|
pub impl Bytewise for Double with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint64(), 8)
}

///|
pub impl Bytewise for Double with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid double width")
  }
  bytes_to_u64(bytes).reinterpret_as_double()
}

///|
/// Owns the decoded contents of a writable file mapping.
/// Opening checks write access, reads the file, and closes the descriptors.
/// Flush and close reopen the path for writing. File identity is not preserved,
/// and path replacement during construction is unsupported.
/// Multiple writable mappings of the same file are unsupported. Each holds an
/// independent array and writes it in full, so later writebacks overwrite
/// earlier ones.
pub struct MappedFile[T] {
  priv path : String
  priv data : Array[T]
  priv view : @base.VectorView[T]
  priv mut closed : Bool
}

///|
pub fn[T] MappedFile::view(self : MappedFile[T]) -> @base.VectorView[T] {
  self.view
}

///|
pub fn[T : Bytewise] MappedFile::flush(self : MappedFile[T]) -> Unit raise {
  try {
    if self.closed {
      raise @base.exception("mapping is closed")
    }
    let width = T::byte_width()
    let chunk_elements = mapping_chunk_elements(width)
    // Keep trailing bytes that do not form a complete element.
    let descriptor = @sys.fileio_open(
      self.path,
      true,
      false,
      false,
      false,
      false,
    )
    {
      errdefer close_after_error(descriptor)
      let mut start = 0
      while start < self.data.length() {
        let count = (self.data.length() - start).min(chunk_elements)
        let chunk = encode_mapping_chunk(self.data, start, count, width)
        write_mapping_bytes(descriptor, chunk)
        start += count
      }
    }
    @sys.fileio_close(descriptor)
  } catch {
    error => raise mapping_error(self.path, error)
  }
}

///|
/// Call when the owning mapping leaves scope to flush and close it explicitly.
pub fn[T : Bytewise] MappedFile::close(self : MappedFile[T]) -> Unit raise {
  if !self.closed {
    self.flush()
    self.closed = true
  }
}

///|
pub fn[T : Bytewise] mmap_file(path : String) -> @base.VectorView[T] raise {
  @base.VectorView::new(read_mapping_data(path)) catch {
    error => raise mapping_error(path, error)
  }
}

///|
pub fn[T : Bytewise] mmap_file_readwrite(path : String) -> MappedFile[T] raise {
  try {
    let data = read_mapping_data(path, require_writable=true)
    { path, data, view: @base.VectorView::new(data), closed: false, }
  } catch {
    error => raise mapping_error(path, error)
  }
}

///|
pub fn[T : Bytewise] mmap_file_new(
  path : String,
  size : Int64,
) -> MappedFile[T] raise {
  try {
    let _ = mapping_element_count(size, T::byte_width())
    let descriptor = @sys.fileio_open(path, true, true, true, false, false)
    {
      errdefer close_after_error(descriptor)
      if size > 0L {
        let _ = @sys.fileio_seek(descriptor, size - 1L)
        write_mapping_bytes(descriptor, b"\x00")
      }
    }
    @sys.fileio_close(descriptor)
  } catch {
    error => raise mapping_error(path, error)
  }
  mmap_file_readwrite(path)
}

///|
fn[T : Bytewise] read_mapping_data(
  path : String,
  require_writable~ : Bool = false,
) -> Array[T] raise {
  let descriptor = @sys.fileio_open(path, false, false, false, false, false)
  let data = {
    errdefer close_after_error(descriptor)
    let (size, regular) = @sys.fstat_descriptor(descriptor)
    if !regular {
      raise @base.exception("not a regular file")
    }
    if require_writable {
      let writable = @sys.fileio_open(path, true, false, false, false, false)
      @sys.fileio_close(writable)
    }
    let width = T::byte_width()
    let count = mapping_element_count(size, width)
    let chunk_elements = mapping_chunk_elements(width)
    let data : Array[T] = Array(capacity=count)
    while data.length() < count {
      let length = (count - data.length()).min(chunk_elements) * width
      let chunk = read_mapping_chunk(descriptor, length)
      for offset = 0; offset < length; offset = offset + width {
        data.push(T::from_bytes(chunk[offset:offset + width]))
      }
    }
    data
  }
  @sys.fileio_close(descriptor)
  data
}

///|
fn mapping_element_count(size : Int64, width : Int32) -> Int32 raise {
  if size < 0L {
    raise @base.exception("invalid file size")
  }
  if width <= 0 {
    raise @base.exception("invalid element width")
  }
  let count = size / width.to_int64()
  if count > 2147483647L {
    raise @base.exception("too many mapping elements")
  }
  count.to_int()
}

///|
fn mapping_chunk_elements(width : Int32) -> Int32 {
  (1048576 / width).max(1)
}

///|
fn[T : Bytewise] encode_mapping_chunk(
  data : Array[T],
  start : Int32,
  count : Int32,
  width : Int32,
) -> Bytes raise {
  let buffer = @buffer.Buffer(capacity=count * width)
  for index in start..<(start + count) {
    let bytes = data[index].to_bytes()
    if bytes.length() != width {
      raise @base.exception("invalid encoded element width")
    }
    buffer.write_bytesview(bytes[:])
  }
  buffer.to_bytes()
}

///|
fn read_mapping_chunk(descriptor : Int32, length : Int32) -> Bytes raise {
  let chunk = Bytes::make(length, 0)
  let received = @sys.fileio_read(descriptor, chunk, length.to_int64()).to_int()
  if received == length {
    return chunk
  }
  let buffer = @buffer.Buffer(capacity=length)
  let mut received = received
  while true {
    if received == 0 {
      raise @base.exception("unexpected end of file")
    }
    buffer.write_bytesview(chunk[:received])
    let remaining = length - buffer.length()
    if remaining == 0 {
      break
    }
    received = @sys.fileio_read(descriptor, chunk, remaining.to_int64()).to_int()
  }
  buffer.to_bytes()
}

///|
fn write_mapping_bytes(descriptor : Int32, bytes : Bytes) -> Unit raise {
  let mut offset = 0
  while offset < bytes.length() {
    let remaining = if offset == 0 { bytes } else { bytes[offset:].to_owned() }
    let written = @sys.fileio_write(
      descriptor,
      remaining,
      remaining.length().to_int64(),
    )
    if written == 0L {
      raise @base.exception("file write made no progress")
    }
    offset += written.to_int()
  }
}

///|
fn close_after_error(descriptor : Int32) -> Unit {
  @sys.fileio_close(descriptor) catch {
    _ => ()
  }
}

///|
fn mapping_error(path : String, error : Error) -> @base.Exception {
  let reason = match error {
    @base.Exception::Exception(message) => message
    _ => error.to_string()
  }
  @base.exception("File \{path} mapping failed: \{reason}")
}
