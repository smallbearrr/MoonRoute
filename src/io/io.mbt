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
pub impl Bytewise for Int16 with fn from_bytes(bytes) {
  check_width(bytes, 2)
  Int16::reinterpret_from_uint16(bytes_to_u64(bytes).to_uint16())
}

///|
pub impl Bytewise for Float with fn to_bytes(value) {
  u64_to_bytes(value.reinterpret_as_uint().to_uint64(), 4)
}

///|
pub impl Bytewise for Float with fn from_bytes(bytes) {
  check_width(bytes, 4)
  Float::reinterpret_from_uint(bytes_to_u64(bytes).to_uint())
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
  for _ in 0..<count {
    result.push(self.read_one())
  }
  result
}

///|
pub fn[T : Bytewise] FileReader::read_one(self : FileReader) -> T raise {
  T::from_bytes(self.read_bytes(T::byte_width())[:])
}

///|
pub fn FileReader::read_bytes(self : FileReader, count : Int32) -> Bytes raise {
  if count == 0 {
    return b""
  }
  if self.closed || count < 0 {
    raise @base.RuntimeError::RuntimeError(@base.FileReadError, self.path)
  }
  if self.stream_error is Some(code) {
    raise @base.RuntimeError::RuntimeError(code, self.path)
  }
  let collected = @buffer.Buffer()
  let mut offset = 0
  while offset < count {
    let length = (count - offset).min(1048576)
    let chunk = Bytes::make(length, 0)
    let received = @sys.fileio_read(self.descriptor, chunk, length.to_int64()) catch {
      error => {
        self.stream_error = Some(@base.FileReadError)
        raise io_error(@base.FileReadError, self.path, error)
      }
    }
    if received == 0L {
      self.stream_error = Some(@base.UnexpectedEndOfFile)
      raise @base.RuntimeError::RuntimeError(
        @base.UnexpectedEndOfFile,
        self.path,
      )
    }
    collected.write_bytesview(chunk[:received.to_int()])
    offset = offset + received.to_int()
    self.position = self.position + received
  }
  collected.to_bytes()
}

///|
pub fn FileReader::read_element_count64(self : FileReader) -> UInt64 raise {
  bytes_to_u64(self.read_bytes(8)[:])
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
}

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
  for value in values {
    self.write_one(value)
  }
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
    @sys.fileio_close(self.descriptor)
  }
}

///|
pub fn FileWriter::close(self : FileWriter) -> Unit raise {
  if !self.closed {
    self.closed = true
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
}

///|
pub fn FileWriter::seek(self : FileWriter, offset : Int64) -> Unit raise {
  if self.closed {
    raise @base.RuntimeError::RuntimeError(@base.FileIOError, self.path)
  }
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
  for i = 0UL; i < count; i = i + 1UL {
    out(T::from_bytes(self.read_bytes(T::byte_width())[:]))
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
  for offset = 0; offset < bytes.length(); {
    let chunk = bytes[offset:offset + (bytes.length() - offset).min(1048576)].to_owned()
    let amount = @sys.fileio_write(
      self.descriptor,
      chunk,
      chunk.length().to_int64(),
    ) catch {
      error => raise io_error(@base.FileWriteError, self.path, error)
    }
    if amount <= 0L {
      raise @base.RuntimeError::RuntimeError(@base.FileWriteError, self.path)
    }
    self.position = self.position + amount
    continue offset + amount.to_int()
  }
}

///|
pub fn FileWriter::write_fingerprint(self : FileWriter) -> Unit raise {
  self.write_bytes(FingerPrint::get_valid().to_bytes()[:])
}
