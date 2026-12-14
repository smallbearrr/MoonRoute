// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/io.hpp

///|
#derive(Eq)
pub(all) enum FingerprintFlag {
  VerifyFingerprint
  HasNoFingerprint
  GenerateFingerprint
}

///|
pub(open) trait Bytewise {
  fn byte_width() -> Int32
  fn to_bytes(Self) -> Bytes
  fn from_bytes(BytesView) -> Self raise
  // When specified, the width is the serialized size required by a tar entry.
  fn encode(Self, @buffer.Buffer, Int32?) -> Unit raise = _
}

///|
impl Bytewise with fn encode(self, target, expected_width) {
  let bytes = self.to_bytes()
  if expected_width is Some(width) {
    check_width(bytes[:], width)
  }
  target.write_bytesview(bytes[:])
}

///|
pub impl Bytewise for FingerPrint with fn byte_width() {
  11
}

///|
pub impl Bytewise for FingerPrint with fn to_bytes(value) {
  FingerPrint::to_bytes(value)
}

///|
pub impl Bytewise for FingerPrint with fn from_bytes(bytes) {
  match FingerPrint::from_bytes(bytes.to_owned()) {
    Some(value) => value
    None => raise @base.exception("invalid fingerprint width")
  }
}

///|
pub impl Bytewise for Byte with fn byte_width() {
  1
}

///|
pub impl Bytewise for Bool with fn byte_width() {
  1
}

///|
pub impl Bytewise for UInt16 with fn byte_width() {
  2
}

///|
pub impl Bytewise for Int16 with fn byte_width() {
  2
}

///|
pub impl Bytewise for UInt32 with fn byte_width() {
  4
}

///|
pub impl Bytewise for Int32 with fn byte_width() {
  4
}

///|
pub impl Bytewise for UInt64 with fn byte_width() {
  8
}

///|
pub impl Bytewise for Int64 with fn byte_width() {
  8
}

///|
pub impl Bytewise for Double with fn byte_width() {
  8
}

///|
pub impl Bytewise for Float with fn byte_width() {
  4
}

///|
pub impl Bytewise for Int16 with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint16().to_uint64(), 2)
}

///|
pub impl Bytewise for Int16 with fn encode(value, target, _) {
  target.write_int16_le(value)
}

///|
pub impl Bytewise for Int16 with fn from_bytes(bytes) {
  check_width(bytes, 2)
  Int16::reinterpret_from_uint16(bytes.unsafe_read_uint16_le(0))
}

///|
pub impl Bytewise for Float with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint().to_uint64(), 4)
}

///|
pub impl Bytewise for Float with fn encode(value, target, _) {
  target.write_float_le(value)
}

///|
pub impl Bytewise for Float with fn from_bytes(bytes) {
  check_width(bytes, 4)
  Float::reinterpret_from_uint(bytes.unsafe_read_uint32_le(0))
}

///|
fn check_width(bytes : BytesView, size : Int32) -> Unit raise {
  if bytes.length() != size {
    raise @base.exception("invalid byte width")
  }
}

///|
pub impl[T : Bytewise] Bytewise for Array[T] with fn byte_width() {
  T::byte_width()
}

///|
pub impl[T : Bytewise] Bytewise for Array[T] with fn to_bytes(values) {
  let bytes = @buffer.Buffer()
  for value in values {
    bytes.write_bytes(value.to_bytes())
  }
  bytes.to_bytes()
}

///|
pub impl[T : Bytewise] Bytewise for Array[T] with fn from_bytes(bytes) {
  let width = T::byte_width()
  if width <= 0 || bytes.length() % width != 0 {
    raise @base.exception("invalid array byte width")
  }
  let values = []
  for offset = 0; offset < bytes.length(); offset = offset + width {
    values.push(T::from_bytes(bytes[offset:offset + width]))
  }
  values
}

///|
pub impl[T : Bytewise] Bytewise for FixedArray[T] with fn byte_width() {
  T::byte_width()
}

///|
pub impl[T : Bytewise] Bytewise for FixedArray[T] with fn to_bytes(values) {
  let bytes = @buffer.Buffer()
  for value in values {
    bytes.write_bytes(value.to_bytes())
  }
  bytes.to_bytes()
}

///|
pub impl[T : Bytewise] Bytewise for FixedArray[T] with fn from_bytes(bytes) {
  let values : Array[T] = Bytewise::from_bytes(bytes)
  FixedArray::from_array(values)
}

///|
fn u64_to_bytes(value : UInt64, size : Int32) -> Bytes {
  Bytes::makei(size, i => (value >> (i * 8)).to_byte())
}

///|
pub impl Bytewise for Byte with fn to_bytes(value) {
  [value]
}

///|
pub impl Bytewise for Byte with fn encode(value, target, _) {
  target.write_byte(value)
}

///|
pub impl Bytewise for Byte with fn from_bytes(bytes) {
  if bytes.length() != 1 {
    raise @base.exception("invalid byte width")
  }
  bytes[0]
}

///|
pub impl Bytewise for Bool with fn to_bytes(value) {
  if value {
    b"\x01"
  } else {
    b"\x00"
  }
}

///|
pub impl Bytewise for Bool with fn encode(value, target, _) {
  target.write_byte(if value { 1 } else { 0 })
}

///|
pub impl Bytewise for Bool with fn from_bytes(bytes) {
  if bytes.length() != 1 {
    raise @base.exception("invalid bool width")
  }
  bytes[0] != 0
}

///|
pub impl Bytewise for UInt16 with fn to_bytes(value) {
  u64_to_bytes(value.to_uint64(), 2)
}

///|
pub impl Bytewise for UInt16 with fn encode(value, target, _) {
  target.write_uint16_le(value)
}

///|
pub impl Bytewise for UInt16 with fn from_bytes(bytes) {
  if bytes.length() != 2 {
    raise @base.exception("invalid uint16 width")
  }
  bytes.unsafe_read_uint16_le(0)
}

///|
pub impl Bytewise for UInt32 with fn to_bytes(value) {
  u64_to_bytes(value.to_uint64(), 4)
}

///|
pub impl Bytewise for UInt32 with fn encode(value, target, _) {
  target.write_uint_le(value)
}

///|
pub impl Bytewise for UInt32 with fn from_bytes(bytes) {
  if bytes.length() != 4 {
    raise @base.exception("invalid uint32 width")
  }
  bytes.unsafe_read_uint32_le(0)
}

///|
pub impl Bytewise for UInt64 with fn to_bytes(value) {
  value.to_le_bytes()
}

///|
pub impl Bytewise for UInt64 with fn encode(value, target, _) {
  target.write_uint64_le(value)
}

///|
pub impl Bytewise for UInt64 with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid uint64 width")
  }
  bytes.unsafe_read_uint64_le(0)
}

///|
pub impl Bytewise for Int32 with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint().to_uint64(), 4)
}

///|
pub impl Bytewise for Int32 with fn encode(value, target, _) {
  target.write_int_le(value)
}

///|
pub impl Bytewise for Int32 with fn from_bytes(bytes) {
  if bytes.length() != 4 {
    raise @base.exception("invalid int32 width")
  }
  bytes.unsafe_read_uint32_le(0).reinterpret_as_int()
}

///|
pub impl Bytewise for Int64 with fn to_bytes(value) {
  value.reinterpret_as_uint64().to_le_bytes()
}

///|
pub impl Bytewise for Int64 with fn encode(value, target, _) {
  target.write_int64_le(value)
}

///|
pub impl Bytewise for Int64 with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid int64 width")
  }
  bytes.unsafe_read_uint64_le(0).reinterpret_as_int64()
}

///|
pub impl Bytewise for Double with fn to_bytes(value) {
  value.reinterpret_as_uint64().to_le_bytes()
}

///|
pub impl Bytewise for Double with fn encode(value, target, _) {
  target.write_double_le(value)
}

///|
pub impl Bytewise for Double with fn from_bytes(bytes) {
  if bytes.length() != 8 {
    raise @base.exception("invalid double width")
  }
  bytes.unsafe_read_uint64_le(0).reinterpret_as_double()
}

///|
pub struct BufferReader {
  bytes : Bytes
  mut position : Int32
  mut failed : Bool
}

///|
pub fn BufferReader::new(bytes : Bytes) -> BufferReader {
  { bytes, position: 0, failed: false, }
}

///|
pub fn BufferReader::get_position(self : BufferReader) -> Int32 {
  if self.failed {
    -1
  } else {
    self.position
  }
}

///|
pub fn[T : Bytewise] BufferReader::read_into(
  self : BufferReader,
  width~ : Int32 = T::byte_width(),
) -> T raise {
  if self.failed || width < 0 || width > self.bytes.length() - self.position {
    self.failed = true
    self.position = self.bytes.length()
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      "<buffer>",
    )
  }
  let value = T::from_bytes(self.bytes[self.position:self.position + width])
  self.position = self.position + width
  value
}

///|
pub fn BufferReader::read_element_count64(self : BufferReader) -> UInt64 raise {
  self.read_into()
}

///|
pub struct BufferWriter {
  bytes : Array[Byte]
}

///|
pub fn BufferWriter::new() -> BufferWriter {
  { bytes: [], }
}

///|
pub fn[T : Bytewise] BufferWriter::write_from(
  self : BufferWriter,
  value : T,
) -> Unit {
  for byte in value.to_bytes() {
    self.bytes.push(byte)
  }
}

///|
pub fn BufferWriter::write_element_count64(
  self : BufferWriter,
  count : UInt64,
) -> Unit {
  self.write_from(count)
}

///|
pub fn BufferWriter::get_buffer(self : BufferWriter) -> Bytes {
  Bytes::from_array(self.bytes[:])
}

///|
pub struct FileReader {
  path : String
  descriptor : Int32
  fingerprint : FingerprintFlag
  mut position : Int64
  mut closed : Bool
  mut stream_error : @base.ErrorCode?
  priv mut read_buffer : Bytes
  priv mut read_start : Int32
  priv mut read_end : Int32
}

///|
pub fn FileReader::new(
  path : String,
  fingerprint : FingerprintFlag,
) -> FileReader raise {
  let descriptor = @sys.fileio_open(path, false, false, false, false, false) catch {
    error => raise io_error(@base.FileOpenError, path, error)
  }
  let reader : FileReader = {
    path,
    descriptor,
    fingerprint,
    position: 0L,
    closed: false,
    stream_error: None,
    read_buffer: b"",
    read_start: 0,
    read_end: 0,
  }
  try {
    if fingerprint == VerifyFingerprint {
      let _ = reader.read_and_check_fingerprint()
    }
  } catch {
    error => {
      @sys.fileio_close(descriptor) catch {
        _ => ()
      }
      raise error
    }
  }
  reader
}

///|
pub fn FileReader::get_size(self : FileReader) -> Int64 raise {
  let (size, regular) = @sys.stat_path(self.path)
  if !regular {
    raise @base.exception("not a regular file: \{self.path}")
  }
  let fingerprint_size = if self.fingerprint == VerifyFingerprint {
    11L
  } else {
    0L
  }
  size - fingerprint_size
}

///|
pub fn[T : Bytewise] FileReader::read_into(
  self : FileReader,
  count : Int32,
) -> Array[T] raise {
  if count < 0 {
    raise @base.exception("negative element count")
  }
  let result = []
  self.read_streaming(count.to_uint64(), value => result.push(value))
  result
}

///|
pub fn[T : Bytewise] FileReader::read_one(self : FileReader) -> T raise {
  let width = T::byte_width()
  T::from_bytes(self.read_value_bytes(width, width))
}

///|
const FILE_READ_BLOCK_SIZE : Int32 = 8388608

///|
pub fn FileReader::read_bytes(self : FileReader, count : Int32) -> Bytes raise {
  if count == 0 {
    return b""
  }
  self.check_read(count)
  let unread = self.read_end - self.read_start
  if count <= unread {
    return self.consume_unread(count).to_owned()
  }
  let chunk = Bytes::make(count.min(FILE_READ_BLOCK_SIZE), 0)
  let prefix = self.consume_unread(unread)
  let received = self.read_chunk(
    chunk,
    (count - prefix.length()).min(chunk.length()),
  )
  self.position += received.to_int64()
  if received == count {
    return chunk
  }
  let collected = @buffer.Buffer()
  collected.write_bytesview(prefix)
  collected.write_bytesview(chunk[:received])
  let mut remaining = count - prefix.length() - received
  while remaining > 0 {
    let received = self.read_chunk(chunk, remaining.min(chunk.length()))
    self.position += received.to_int64()
    collected.write_bytesview(chunk[:received])
    remaining -= received
  }
  collected.to_bytes()
}

///|
fn FileReader::check_read(self : FileReader, count : Int32) -> Unit raise {
  if self.closed || count < 0 {
    raise @base.RuntimeError::RuntimeError(@base.FileReadError, self.path)
  }
  if self.stream_error is Some(code) {
    raise @base.RuntimeError::RuntimeError(code, self.path)
  }
}

///|
fn FileReader::read_chunk(
  self : FileReader,
  bytes : Bytes,
  count : Int32,
) -> Int32 raise {
  let received = @sys.fileio_read(self.descriptor, bytes, count.to_int64()) catch {
    error => {
      self.stream_error = Some(@base.FileReadError)
      raise io_error(@base.FileReadError, self.path, error)
    }
  }
  if received == 0L {
    self.stream_error = Some(@base.UnexpectedEndOfFile)
    raise @base.RuntimeError::RuntimeError(@base.UnexpectedEndOfFile, self.path)
  }
  received.to_int()
}

///|
fn FileReader::consume_unread(self : FileReader, count : Int32) -> BytesView {
  let start = self.read_start
  self.read_start += count
  self.position += count.to_int64()
  let bytes = self.read_buffer[start:self.read_start]
  if self.read_start == self.read_end {
    self.clear_read_buffer()
  }
  bytes
}

///|
fn FileReader::clear_read_buffer(self : FileReader) -> Unit {
  self.read_buffer = b""
  self.read_start = 0
  self.read_end = 0
}

///|
fn FileReader::read_value_bytes(
  self : FileReader,
  width : Int32,
  read_ahead : Int32,
) -> BytesView raise {
  if width <= 0 {
    return self.read_bytes(width)[:]
  }
  self.check_read(width)
  // Keep the descriptor's read-ahead separate from the bytes consumed by callers.
  if self.read_start == self.read_end {
    let chunk = Bytes::make(read_ahead, 0)
    let received = self.read_chunk(chunk, read_ahead)
    self.read_buffer = chunk
    self.read_start = 0
    self.read_end = received
  }
  if self.read_end - self.read_start < width {
    return self.read_bytes(width)[:]
  }
  self.consume_unread(width)
}

///|
pub fn FileReader::read_element_count64(self : FileReader) -> UInt64 raise {
  self.read_one()
}

///|
pub fn FileReader::read_and_check_fingerprint(self : FileReader) -> Bool raise {
  verify_fingerprint(self.path, self.read_bytes(11))
  true
}

///|
pub struct FileWriter {
  path : String
  descriptor : Int32
  fingerprint : FingerprintFlag
  mut position : Int64
  mut closed : Bool
  priv mut buffer : Bytes
  priv mut buffered : Int32
  priv mut flushed : Int32
  priv mut drain_staged : (() -> Unit raise)?
}

///|
const FILE_WRITE_BUFFER_SIZE : Int32 = 1048576

///|
// Only use this view on Bytes allocated and owned by FileWriter.
fn writable_file_buffer(bytes : Bytes) -> FixedArray[Byte] = "%identity"

///|
pub fn FileWriter::new(
  path : String,
  fingerprint : FingerprintFlag,
) -> FileWriter raise {
  let descriptor = @sys.fileio_open(path, true, true, true, false, false) catch {
    error => raise io_error(@base.FileOpenError, path, error)
  }
  let writer : FileWriter = {
    path,
    descriptor,
    fingerprint,
    position: 0L,
    closed: false,
    buffer: b"",
    buffered: 0,
    flushed: 0,
    drain_staged: None,
  }
  try {
    if fingerprint == GenerateFingerprint {
      writer.write_fingerprint()
    }
  } catch {
    error => {
      @sys.fileio_close(descriptor) catch {
        _ => ()
      }
      raise error
    }
  }
  writer
}

///|
pub fn[T : Bytewise] FileWriter::write_from(
  self : FileWriter,
  values : ArrayView[T],
) -> Unit raise {
  if values.is_empty() {
    return
  }
  let size = values.length().to_int64() * T::byte_width().max(0).to_int64()
  let encoded = @buffer.Buffer(
    capacity=size.min(FILE_WRITE_BUFFER_SIZE.to_int64()).to_int(),
  )
  for value in values {
    value.encode(encoded, None)
    if encoded.length() >= FILE_WRITE_BUFFER_SIZE {
      self.write_bytes(encoded.to_bytes()[:])
      encoded.reset()
    }
  }
  self.write_bytes(encoded.to_bytes()[:])
}

///|
pub fn[T : Bytewise] FileWriter::write_one(
  self : FileWriter,
  value : T,
) -> Unit raise {
  self.write_bytes(value.to_bytes()[:])
}

///|
pub fn FileWriter::write_element_count64(
  self : FileWriter,
  count : UInt64,
) -> Unit raise {
  self.write_one(count)
}

///|
pub fn FileWriter::skip_to_beginning(self : FileWriter) -> Unit raise {
  self.seek(if self.fingerprint == GenerateFingerprint { 11L } else { 0L })
}

///|
fn io_error(
  code : @base.ErrorCode,
  path : String,
  error : Error,
) -> @base.RuntimeError {
  @base.RuntimeError::RuntimeError(code, path + " : " + error.to_string())
}

///|
fn verify_fingerprint(path : String, bytes : Bytes) -> Unit raise {
  let loaded = match FingerPrint::from_bytes(bytes) {
    Some(value) if value.is_valid() => value
    _ => raise @base.RuntimeError::RuntimeError(@base.InvalidFingerprint, path)
  }
  let expected = FingerPrint::get_valid()
  if !expected.is_data_compatible(loaded) {
    let message = if !expected.is_abi_compatible(loaded) {
      path +
      " was prepared on " +
      loaded.get_operating_system_string() +
      " (\{loaded.get_pointer_bytes() * 8}-bit, " +
      loaded.get_endianness_string() +
      ") but this is " +
      expected.get_operating_system_string() +
      " (\{expected.get_pointer_bytes() * 8}-bit, " +
      expected.get_endianness_string() +
      "); datasets are not portable across platforms and must be re-processed on the target platform"
    } else {
      path +
      " prepared with \{loaded.get_major_version()}.\{loaded.get_minor_version()}.\{loaded.get_patch_version()} but this is " +
      @base.VERSION
    }
    raise @base.RuntimeError::RuntimeError(
      @base.IncompatibleFileVersion,
      message,
    )
  }
}

///|
pub fn FileReader::close(self : FileReader) -> Unit raise {
  if !self.closed {
    self.closed = true
    self.clear_read_buffer()
    @sys.fileio_close(self.descriptor)
  }
}

///|
pub fn FileWriter::close(self : FileWriter) -> Unit raise {
  if !self.closed {
    self.flush()
    self.closed = true
    self.buffer = b""
    @sys.fileio_close(self.descriptor)
  }
}

///|
pub fn FileReader::seek(self : FileReader, offset : Int64) -> Unit raise {
  if self.closed {
    raise @base.RuntimeError::RuntimeError(@base.FileIOError, self.path)
  }
  self.position = @sys.fileio_seek(self.descriptor, offset) catch {
    error => raise io_error(@base.FileIOError, self.path, error)
  }
  self.clear_read_buffer()
}

///|
pub fn FileWriter::seek(self : FileWriter, offset : Int64) -> Unit raise {
  if self.closed {
    raise @base.RuntimeError::RuntimeError(@base.FileIOError, self.path)
  }
  self.flush()
  self.position = @sys.fileio_seek(self.descriptor, offset) catch {
    error => raise io_error(@base.FileIOError, self.path, error)
  }
}

///|
pub fn FileReader::skip(
  self : FileReader,
  count : UInt64,
  element_width~ : Int32 = 1,
) -> Unit raise {
  self.seek(checked_offset(self.position, count, element_width))
}

///|
pub fn FileWriter::skip(
  self : FileWriter,
  count : UInt64,
  element_width~ : Int32 = 1,
) -> Unit raise {
  self.seek(checked_offset(self.position, count, element_width))
}

///|
fn checked_offset(
  position : Int64,
  count : UInt64,
  width : Int32,
) -> Int64 raise {
  if width <= 0 ||
    count > (9223372036854775807L - position).to_uint64() / width.to_uint64() {
    raise @base.exception("file offset overflow")
  }
  position + (count * width.to_uint64()).to_int64()
}

///|
pub fn FileReader::read_vector_size(
  self : FileReader,
  element_width~ : Int32 = 1,
) -> UInt64 raise {
  let count = self.read_element_count64()
  self.skip(count, element_width~)
  count
}

///|
pub fn[T : Bytewise] FileReader::read_streaming(
  self : FileReader,
  count : UInt64,
  out : (T) -> Unit raise,
) -> Unit raise {
  self.read_values(count, out)
}

///|
fn[T : Bytewise] FileReader::read_values(
  self : FileReader,
  count : UInt64,
  out : (T) -> Unit raise,
  entry~ : String? = None,
) -> Unit raise {
  if count == 0UL {
    return
  }
  let width = T::byte_width()
  let elements_per_block = (FILE_READ_BLOCK_SIZE / width.max(1))
    .max(1)
    .to_uint64()
  for i = 0UL; i < count; i = i + 1UL {
    let bytes = try {
      if width > 0 && width <= self.read_end - self.read_start {
        self.consume_unread(width)
      } else {
        let read_ahead = (count - i).min(elements_per_block).to_int() *
          width.max(0)
        self.read_value_bytes(width, read_ahead)
      }
    } catch {
      error =>
        match entry {
          Some(name) =>
            raise io_error(@base.FileReadError, self.path + " : " + name, error)
          None => raise error
        }
    }
    out(T::from_bytes(bytes))
  }
}

///|
pub fn FileReader::read_line(self : FileReader, count : Int32) -> Bytes raise {
  if count <= 0 {
    return b""
  }
  let result = FixedArray::make(count, b'\x00')
  let mut index = 0
  while index < count {
    let previous_position = self.position
    let byte = self.read_bytes(1) catch { _ => break }
    if byte[0] == b'\n' {
      break
    }
    if index == count - 1 {
      self.seek(previous_position)
      self.stream_error = Some(@base.FileReadError)
      break
    }
    result[index] = byte[0]
    index = index + 1
  }
  Bytes::from_array(result[:])
}

///|
pub fn FileWriter::write_bytes(
  self : FileWriter,
  bytes : BytesView,
) -> Unit raise {
  if self.closed {
    raise @base.RuntimeError::RuntimeError(@base.FileWriteError, self.path)
  }
  if bytes.is_empty() {
    return
  }
  self.drain_staged_bytes()
  if bytes.length().to_int64() > 9223372036854775807L - self.position {
    raise @base.RuntimeError::RuntimeError(@base.FileWriteError, self.path)
  }
  if self.buffer.is_empty() {
    self.buffer = Bytes::make(FILE_WRITE_BUFFER_SIZE, 0)
  }
  for offset = 0; offset < bytes.length(); {
    if self.buffered == FILE_WRITE_BUFFER_SIZE {
      self.flush()
    }
    let count = (bytes.length() - offset).min(
      FILE_WRITE_BUFFER_SIZE - self.buffered,
    )
    writable_file_buffer(self.buffer).blit_from_bytesview(
      self.buffered,
      bytes[offset:offset + count],
    )
    self.buffered += count
    self.position += count.to_int64()
    // A full buffer remains accepted until another chunk or an explicit flush.
    // This lets the tar writer account for the block before any short write.
    continue offset + count
  }
}

///|
/// Writes pending bytes to the file. After an error, a retry resumes at the
/// first byte the file has not accepted.
pub fn FileWriter::flush(self : FileWriter) -> Unit raise {
  if self.closed {
    raise @base.RuntimeError::RuntimeError(@base.FileWriteError, self.path)
  }
  self.drain_staged_bytes()
  self.flush_pending((bytes, count) => {
    @sys.fileio_write(self.descriptor, bytes, count)
  })
}

///|
fn FileWriter::drain_staged_bytes(self : FileWriter) -> Unit raise {
  if self.drain_staged is Some(drain) {
    // Submitting a tar block reenters write_bytes through the tar sink.
    self.drain_staged = None
    defer {
      self.drain_staged = Some(drain)
    }
    drain()
  }
}

///|
fn FileWriter::flush_pending(
  self : FileWriter,
  write : (Bytes, Int64) -> Int64 raise,
) -> Unit raise {
  while self.flushed < self.buffered {
    let count = self.buffered - self.flushed
    let chunk = if self.flushed == 0 {
      self.buffer
    } else {
      self.buffer[self.flushed:self.buffered].to_owned()
    }
    let amount = write(chunk, count.to_int64()) catch {
      error => raise io_error(@base.FileWriteError, self.path, error)
    }
    if amount <= 0L {
      raise @base.RuntimeError::RuntimeError(@base.FileWriteError, self.path)
    }
    self.flushed += amount.to_int()
  }
  self.buffered = 0
  self.flushed = 0
}

///|
pub fn FileWriter::write_fingerprint(self : FileWriter) -> Unit raise {
  self.write_bytes(FingerPrint::get_valid().to_bytes()[:])
}
