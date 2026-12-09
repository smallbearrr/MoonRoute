// MoonRoute infrastructure, no OSRM source.

///|
pub(all) enum TarErrorKind {
  Truncated
  Corrupt
  Unsupported
  InvalidArgument
}

///|
pub suberror TarError {
  TarError(TarErrorKind, String)
}

///|
pub fn TarError::to_string(self : TarError) -> String {
  match self {
    TarError(kind, message) => {
      let label = match kind {
        Truncated => "Truncated"
        Corrupt => "Corrupt"
        Unsupported => "Unsupported"
        InvalidArgument => "InvalidArgument"
      }
      "\{label}: \{message}"
    }
  }
}

///|
pub(all) struct TarEntry {
  name : String
  size : Int64
  data_offset : Int64
}

///|
pub struct TarIndex {
  entries_ : Array[TarEntry]
  by_name : Map[String, TarEntry]
  end_ : Int64
}

///|
pub fn TarIndex::entries(self : TarIndex) -> Array[TarEntry] {
  self.entries_.copy()
}

///|
pub fn TarIndex::find(self : TarIndex, name : String) -> TarEntry? {
  self.by_name.get(name)
}

///|
pub fn TarIndex::end_of_archive(self : TarIndex) -> Int64 {
  self.end_
}

///|
fn tar_error(kind : TarErrorKind, message : String) -> TarError {
  TarError(kind, message)
}

///|
const BLOCK_SIZE = 512

///|
const RECORD_SIZE = 10240

///|
const MAX_OFFSET = 9223372036854775807L

///|
fn padding(size : Int64, alignment : Int64) -> Int64 {
  (alignment - size % alignment) % alignment
}

///|
fn decode_name(bytes : BytesView) -> String raise TarError {
  @utf8.decode(bytes) catch {
    _ => raise tar_error(Corrupt, "invalid UTF-8 name")
  }
}

///|
fn field_string(field : BytesView) -> String raise TarError {
  let mut end = 0
  while end < field.length() && field[end] != b'\x00' {
    end = end + 1
  }
  decode_name(field[:end])
}

///|
fn parse_number(field : BytesView) -> Int64 raise TarError {
  let first = field[0].to_int()
  if (first & 0x80) != 0 {
    if (first & 0x40) != 0 {
      raise tar_error(Unsupported, "negative base-256 number")
    }
    let mut value = (first & 0x7f).to_int64()
    for byte in field[1:] {
      let digit = byte.to_int().to_int64()
      if value > (MAX_OFFSET - digit) / 256L {
        raise tar_error(
          Unsupported,
          "base-256 number exceeds signed 64-bit range",
        )
      }
      value = value * 256L + digit
    }
    return value
  }

  let mut value = 0L
  let mut terminated = false
  let mut saw_digit = false
  for byte in field {
    match byte {
      b' ' => if saw_digit { terminated = true }
      b'\x00' => terminated = true
      b'0'..<=b'7' if !terminated => {
        saw_digit = true
        let digit = (byte.to_int() - 48).to_int64()
        if value > (MAX_OFFSET - digit) / 8L {
          raise tar_error(Corrupt, "octal number exceeds signed 64-bit range")
        }
        value = value * 8L + digit
      }
      _ => raise tar_error(Corrupt, "invalid octal number")
    }
  }
  value
}

///|
fn checksum_ok(block : Bytes) -> Bool {
  let expected = parse_number(block[148:156]) catch { _ => return false }
  let mut unsigned_sum = 0
  let mut signed_sum = 0
  for i in 0..<BLOCK_SIZE {
    let byte = if i >= 148 && i < 156 { 32 } else { block[i].to_int() }
    unsigned_sum = unsigned_sum + byte
    signed_sum = signed_sum + (if byte < 128 { byte } else { byte - 256 })
  }
  expected == unsigned_sum.to_int64() || expected == signed_sum.to_int64()
}

///|
fn read_block(
  total_size : Int64,
  read_at : (Int64, Int32) -> Bytes raise,
  offset : Int64,
) -> Bytes raise {
  if total_size - offset < BLOCK_SIZE.to_int64() {
    raise tar_error(Truncated, "incomplete tar block")
  }
  let block = read_at(offset, BLOCK_SIZE)
  if block.length() != BLOCK_SIZE {
    raise tar_error(Truncated, "incorrect tar block length")
  }
  block
}

///|
fn next_header(
  data_start : Int64,
  size : Int64,
  total_size : Int64,
) -> Int64 raise TarError {
  let available = total_size - data_start
  let pad = padding(size, BLOCK_SIZE.to_int64())
  if size > available || pad > available - size {
    raise tar_error(Truncated, "entry data or padding exceeds archive")
  }
  data_start + size + pad
}

///|
fn read_metadata(
  total_size : Int64,
  read_at : (Int64, Int32) -> Bytes raise,
  data_start : Int64,
  size : Int64,
) -> Bytes raise {
  if size > 2147483647L {
    raise tar_error(
      Unsupported,
      "extended metadata exceeds byte array capacity",
    )
  }
  let data = @buffer.Buffer()
  for pos = 0L; pos < size; pos = pos + BLOCK_SIZE.to_int64() {
    let block = read_block(total_size, read_at, data_start + pos)
    let count = (size - pos).min(BLOCK_SIZE.to_int64()).to_int()
    data.write_bytesview(block[:count])
  }
  data.to_bytes()
}

///|
fn parse_decimal(digits : BytesView, limit : Int64) -> Int64 raise TarError {
  if digits.length() == 0 {
    raise tar_error(Corrupt, "missing pax number")
  }
  let mut value = 0L
  for byte in digits {
    let digit = (byte.to_int() - 48).to_int64()
    if digit < 0L ||
      digit > 9L ||
      value > limit / 10L ||
      (value == limit / 10L && digit > limit % 10L) {
      raise tar_error(Corrupt, "invalid pax number")
    }
    value = value * 10L + digit
  }
  value
}

///|
fn parse_pax(
  data : Bytes,
  attributes : Map[String, BytesView],
) -> Unit raise TarError {
  for pos = 0; pos < data.length(); {
    let mut space = pos
    while space < data.length() && data[space] >= b'0' && data[space] <= b'9' {
      space = space + 1
    }
    if space == data.length() || data[space] != b' ' {
      raise tar_error(Corrupt, "invalid pax record length")
    }
    let limit = (data.length() - pos).to_int64()
    let length = parse_decimal(data[pos:space], limit).to_int()
    if length - (space - pos) < 4 || data[pos + length - 1] != b'\n' {
      raise tar_error(Corrupt, "invalid pax record")
    }
    let end = pos + length - 1
    let mut equals = space + 1
    while equals < end && data[equals] != b'=' {
      equals = equals + 1
    }
    if equals == space + 1 || equals == end {
      raise tar_error(Corrupt, "invalid pax key")
    }
    let key = data[space + 1:equals]
    if key == b"path"[:] {
      attributes["path"] = data[equals + 1:end].to_owned()[:]
    } else if key == b"size"[:] {
      attributes["size"] = data[equals + 1:end].to_owned()[:]
    } else if key.length() >= 11 && key[:11] == b"GNU.sparse."[:] {
      raise tar_error(Unsupported, "sparse entry data is not contiguous")
    }
    continue pos + length
  }
}

///|
fn pax_value(
  entry : Map[String, BytesView],
  global : Map[String, BytesView],
  key : String,
) -> BytesView? {
  let value = match entry.get(key) {
    Some(_) as found => found
    None => global.get(key)
  }
  match value {
    Some(value) if value.length() > 0 => Some(value)
    _ => None
  }
}

///|
fn entry_name(
  block : Bytes,
  path : BytesView?,
  long_name : String?,
) -> String raise TarError {
  match (path, long_name) {
    (Some(value), _) => decode_name(value)
    (None, Some(value)) => value
    (None, None) => {
      let name = field_string(block[:100])
      // GNU headers use this part of the block for other fields.
      if block[257:263] == b"ustar\x00"[:] {
        let prefix = field_string(block[345:500])
        if prefix != "" {
          return prefix + "/" + name
        }
      }
      name
    }
  }
}

///|
pub fn read_index(
  total_size : Int64,
  read_at : (Int64, Int32) -> Bytes raise,
) -> TarIndex raise {
  if total_size < 0L {
    raise tar_error(InvalidArgument, "negative archive length")
  }
  let entries = []
  let by_name = Map([])
  let global_pax = Map([])
  let mut local_pax = Map([])
  let mut long_name = None
  let mut offset = 0L
  while offset < total_size {
    let block = read_block(total_size, read_at, offset)
    let data_start = offset + BLOCK_SIZE.to_int64()
    if block == zero_block {
      if data_start < total_size &&
        read_block(total_size, read_at, data_start) != zero_block {
        raise tar_error(Corrupt, "single zero block before another header")
      }
      break
    }
    if !checksum_ok(block) {
      raise tar_error(Corrupt, "header checksum mismatch")
    }
    match block[156] {
      b'x' | b'g' | b'L' | b'K' as kind => {
        let size = parse_number(block[124:136])
        offset = next_header(data_start, size, total_size)
        match kind {
          b'x' | b'g' => {
            let data = read_metadata(total_size, read_at, data_start, size)
            parse_pax(data, if kind == b'x' { local_pax } else { global_pax })
          }
          b'L' => {
            let data = read_metadata(total_size, read_at, data_start, size)
            long_name = Some(field_string(data[:]))
          }
          _ => () // A long link target does not affect the index.
        }
      }
      b'S' =>
        raise tar_error(Unsupported, "sparse entry data is not contiguous")
      kind => {
        let size = match pax_value(local_pax, global_pax, "size") {
          Some(value) => parse_decimal(value, MAX_OFFSET)
          None => parse_number(block[124:136])
        }
        offset = next_header(data_start, size, total_size)
        if kind == b'0' || kind == b'\x00' {
          let path = pax_value(local_pax, global_pax, "path")
          let name = entry_name(block, path, long_name)
          if name == "" || name.contains("\u{0}") {
            raise tar_error(Corrupt, "invalid entry name")
          }
          // Old headers also represented directories with a trailing slash.
          if kind != b'\x00' || !name.has_suffix("/") {
            let entry : TarEntry = { name, size, data_offset: data_start, }
            entries.push(entry)
            by_name[name] = entry
          }
        }
        long_name = None
        local_pax = Map([])
      }
    }
  }
  { entries_: entries, by_name, end_: offset, }
}

///|
let zero_block : Bytes = Bytes::make(BLOCK_SIZE, b'\x00')

///|
fn put_field(
  block : FixedArray[Byte],
  start : Int32,
  contents : BytesView,
) -> Unit {
  for i, byte in contents {
    block[start + i] = byte
  }
}

///|
fn put_octal(
  block : FixedArray[Byte],
  start : Int32,
  digits : Int32,
  value : Int64,
) -> Unit {
  let mut rest = value
  for i = start + digits - 1; i >= start; i = i - 1 {
    block[i] = (48L + rest % 8L).to_int().to_byte()
    rest = rest / 8L
  }
}

///|
fn write_pax_record(
  data : @buffer.Buffer,
  key : String,
  value : String,
) -> Unit {
  let body = @utf8.encode("\{key}=\{value}\n"[:])
  let fixed_length = body.length().to_int64() + 1L
  let mut length = fixed_length + 1L
  while length != fixed_length + length.to_string().length().to_int64() {
    length = fixed_length + length.to_string().length().to_int64()
  }
  data.write_string_utf8("\{length} "[:])
  data.write_bytesview(body[:])
}

///|
fn header_block(
  name : BytesView,
  size : Int64,
  kind : Byte,
  prefix : BytesView,
) -> Bytes {
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  put_field(block, 0, name)
  put_octal(block, 100, 7, 0o644)
  put_octal(block, 108, 7, 0)
  put_octal(block, 116, 7, 0)
  put_octal(block, 124, 11, size)
  put_octal(block, 136, 11, 0)
  block[156] = kind
  put_field(block, 257, b"ustar\x0000"[:])
  put_octal(block, 329, 7, 0)
  put_octal(block, 337, 7, 0)
  put_field(block, 345, prefix)
  let mut sum = 8L * 32L
  for byte in block {
    sum = sum + byte.to_int().to_int64()
  }
  put_octal(block, 148, 6, sum)
  block[155] = b' '
  Bytes::from_array(block[:])
}

///|
fn split_name(raw : Bytes) -> (BytesView, BytesView)? {
  if raw.length() <= 100 {
    return Some((b""[:], raw[:]))
  }
  // A slash is a UTF-8 character boundary, so both fields can use byte slices.
  for i = (raw.length() - 2).min(155)
      i >= (raw.length() - 101).max(1)
      i = i - 1 {
    if raw[i] == b'/' {
      return Some((raw[:i], raw[i + 1:]))
    }
  }
  None
}

///|
pub fn encode_entry_header(name : String, size : Int64) -> Bytes raise TarError {
  if name == "" || name.has_suffix("/") || name.contains("\u{0}") || size < 0L {
    raise tar_error(InvalidArgument, "invalid entry name or size")
  }
  let raw = @utf8.encode(name[:])
  let needs_size = size > 0o77777777777L
  let pax = @buffer.Buffer()
  let (prefix, basename) = match split_name(raw) {
    Some(parts) => parts
    None => {
      write_pax_record(pax, "path", name)
      (b""[:], b"PaxEntry"[:])
    }
  }
  if needs_size {
    write_pax_record(pax, "size", size.to_string())
  }
  let size_field = if needs_size { 0L } else { size }
  let header = header_block(basename, size_field, b'0', prefix)
  if pax.is_empty() {
    return header
  }
  let extension = pax.to_bytes()
  let extension_size = extension.length().to_int64()
  let out = @buffer.Buffer()
  let extension_header = header_block(
    b"PaxHeader"[:],
    extension_size,
    b'x',
    b""[:],
  )
  out.write_bytesview(extension_header[:])
  out.write_bytesview(extension[:])
  out.write_bytesview(
    zero_block[:padding(extension_size, BLOCK_SIZE.to_int64()).to_int()],
  )
  out.write_bytesview(header[:])
  out.to_bytes()
}

///|
pub struct TarWriter {
  sink_ : (BytesView) -> Unit raise
  mut written_ : Int64
  mut active_ : Bool
  mut finished_ : Bool
  mut remaining_ : Int64
}

///|
pub fn TarWriter::new(sink : (BytesView) -> Unit raise) -> TarWriter {
  {
    sink_: sink,
    written_: 0L,
    active_: false,
    finished_: false,
    remaining_: 0L,
  }
}

///|
fn TarWriter::emit(self : TarWriter, bytes : BytesView) -> Unit raise {
  if bytes.length() != 0 {
    (self.sink_)(bytes)
    self.written_ = self.written_ + bytes.length().to_int64()
  }
}

///|
pub fn TarWriter::begin_entry(
  self : TarWriter,
  name : String,
  size : Int64,
) -> Unit raise {
  if self.finished_ {
    raise tar_error(InvalidArgument, "archive is finished")
  }
  if self.remaining_ != 0L {
    raise tar_error(InvalidArgument, "previous entry is incomplete")
  }
  let header = encode_entry_header(name, size)
  let alignment = BLOCK_SIZE.to_int64()
  let overhead = padding(self.written_, alignment) +
    header.length().to_int64() +
    padding(size, alignment)
  let available = MAX_OFFSET - self.written_
  if overhead > available || size > available - overhead {
    raise tar_error(InvalidArgument, "entry exceeds archive offset range")
  }
  if self.active_ {
    self.end_entry()
  }
  self.emit(header[:])
  self.active_ = true
  self.remaining_ = size
}

///|
pub fn TarWriter::write(self : TarWriter, bytes : BytesView) -> Unit raise {
  if self.finished_ || !self.active_ {
    raise tar_error(InvalidArgument, "no open entry")
  }
  let count = bytes.length().to_int64()
  if count > self.remaining_ {
    raise tar_error(InvalidArgument, "entry write exceeds declared size")
  }
  self.emit(bytes)
  self.remaining_ = self.remaining_ - count
}

///|
pub fn TarWriter::end_entry(self : TarWriter) -> Unit raise {
  if self.finished_ || !self.active_ || self.remaining_ != 0L {
    raise tar_error(InvalidArgument, "no complete entry to end")
  }
  let pad = padding(self.written_, BLOCK_SIZE.to_int64()).to_int()
  self.emit(zero_block[:pad])
  self.active_ = false
}

///|
pub fn TarWriter::finish(self : TarWriter) -> Unit raise {
  if self.finished_ || self.remaining_ != 0L {
    raise tar_error(InvalidArgument, "cannot finish archive")
  }
  let block = BLOCK_SIZE.to_int64()
  let record = RECORD_SIZE.to_int64()
  let zeros = padding(self.written_, block) + 2L * block
  let count = zeros + padding(self.written_ % record + zeros, record)
  if count > MAX_OFFSET - self.written_ {
    raise tar_error(InvalidArgument, "archive end exceeds offset range")
  }
  let tail = Bytes::make(count.to_int(), b'\x00')
  self.emit(tail[:])
  self.active_ = false
  self.finished_ = true
}

///|
pub fn TarWriter::bytes_written(self : TarWriter) -> Int64 {
  self.written_
}
