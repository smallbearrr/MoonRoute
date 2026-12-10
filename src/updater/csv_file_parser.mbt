// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/updater/csv_file_parser.hpp

///|
pub type Iterator = Int32

///|
pub type KeyParser[Key] = (Bytes, Iterator) -> (Key, Iterator)?

///|
pub type ValueParser[Value] = (Bytes, Iterator) -> (Value, Iterator)?

///|
pub type ParseFn[Key, Value] = (Bytes, Iterator, Iterator, Array[(Key, Value)]) -> (
  Bool,
  Iterator,
)

///|
pub(open) trait HasSource {
  fn source(Self) -> Byte
  fn with_source(Self, Byte) -> Self
}

///|
pub impl HasSource for SpeedSource with fn source(self) {
  self.source
}

///|
pub impl HasSource for SpeedSource with fn with_source(self, source) {
  { ..self, source, }
}

///|
pub impl HasSource for PenaltySource with fn source(self) {
  self.source
}

///|
pub impl HasSource for PenaltySource with fn with_source(self, source) {
  { ..self, source, }
}

///|
pub struct CSVFilesParser[Key, Value] {
  start_index : Int32
  parse_fn : ParseFn[Key, Value]
}

///|
pub fn[Key, Value] CSVFilesParser::new(
  start_index : Int32,
  key_parser : KeyParser[Key],
  value_parser : ValueParser[Value],
) -> CSVFilesParser[Key, Value] {
  let parse_fn : ParseFn[Key, Value] = fn(bytes, first, last, result) {
    parse_csv_records(bytes, first, last, result, key_parser, value_parser)
  }
  { start_index, parse_fn, }
}

///|
pub fn[Key : Compare + Eq, Value : HasSource] CSVFilesParser::parse_files(
  self : CSVFilesParser[Key, Value],
  csv_filenames : Array[String],
) -> LookupTable[Key, Value] raise {
  let lookup : Array[(Key, Value)] = []
  for index, filename in csv_filenames {
    let values = parse_csv_file(self, filename, self.start_index + index)
    for item in values {
      lookup.push(item)
    }
  }
  lookup.sort_by(fn(left, right) {
    if left.0 > right.0 {
      -1
    } else if left.0 < right.0 {
      1
    } else {
      right.1.source().compare(left.1.source())
    }
  })
  let unique : Array[(Key, Value)] = []
  for entry in lookup {
    if unique.is_empty() || unique.last().unwrap().0 != entry.0 {
      unique.push(entry)
    }
  }
  @base.Log::new(@base.LogInfo)
  .write(
    "In total loaded \{csv_filenames.length()} file(s) with a total of \{unique.length()} unique values",
  )
  .flush()
  { lookup: unique, }
}

///|
fn[Key, Value : HasSource] parse_csv_file(
  parser : CSVFilesParser[Key, Value],
  filename : String,
  file_id : Int32,
) -> Array[(Key, Value)] raise {
  let contents = read_csv_file(filename) catch {
    @base.Exception::Exception(message) =>
      raise @base.exception("exception in loading \{filename}:\n \{message}")
    error => raise error
  }
  if contents.length() == 0 {
    return []
  }
  let entries : Array[(Key, Value)] = []
  let (ok, cursor) = (parser.parse_fn)(contents, 0, contents.length(), entries)
  if !ok || cursor != contents.length() {
    raise @base.exception(csv_parse_error(filename, contents, cursor))
  }
  let sourced : Array[(Key, Value)] = []
  for (key, value) in entries {
    sourced.push((key, value.with_source(file_id.to_byte())))
  }
  @base.Log::new(@base.LogInfo)
  .write("Loaded \{filename} with \{sourced.length()}values")
  .flush()
  sourced
}

///|
fn read_csv_file(filename : String) -> Bytes raise {
  let descriptor = @sys.fileio_open(filename, false, false, false, false, false)
  errdefer @sys.fileio_close(descriptor)
  let contents : Array[Byte] = Array(capacity=8192)
  let mut done = false
  while !done {
    let buffer = Bytes::make(8192, 0)
    let count = @sys.fileio_read(descriptor, buffer, 8192L)
    if count == 0L {
      done = true
    } else {
      for byte in buffer[:count.to_int()] {
        contents.push(byte)
      }
    }
  }
  @sys.fileio_close(descriptor)
  Bytes::from_array(contents[:])
}

///|
fn[Key, Value] parse_csv_records(
  bytes : Bytes,
  first : Iterator,
  last : Iterator,
  result : Array[(Key, Value)],
  key_parser : KeyParser[Key],
  value_parser : ValueParser[Value],
) -> (Bool, Iterator) {
  match parse_csv_line(bytes, first, last, key_parser, value_parser) {
    Some((key, value, cursor)) => {
      result.push((key, value))
      parse_csv_following_records(
        bytes, cursor, last, result, key_parser, value_parser,
      )
    }
    None => {
      let mut cursor = first
      while cursor < last && csv_eol_width(bytes, cursor, last) > 0 {
        cursor = cursor + csv_eol_width(bytes, cursor, last)
      }
      if cursor == last {
        (true, cursor)
      } else {
        (false, first)
      }
    }
  }
}

///|
fn[Key, Value] parse_csv_following_records(
  bytes : Bytes,
  first : Iterator,
  last : Iterator,
  result : Array[(Key, Value)],
  key_parser : KeyParser[Key],
  value_parser : ValueParser[Value],
) -> (Bool, Iterator) {
  if first == last {
    return (true, first)
  }
  let eol_width = csv_eol_width(bytes, first, last)
  if eol_width == 0 {
    return (false, first)
  }
  let next = first + eol_width
  if contains_only_csv_eols(bytes, next, last) {
    return (true, last)
  }
  match parse_csv_line(bytes, next, last, key_parser, value_parser) {
    Some((key, value, cursor)) => {
      result.push((key, value))
      parse_csv_following_records(
        bytes, cursor, last, result, key_parser, value_parser,
      )
    }
    None => (false, next)
  }
}

///|
fn[Key, Value] parse_csv_line(
  bytes : Bytes,
  first : Iterator,
  last : Iterator,
  key_parser : KeyParser[Key],
  value_parser : ValueParser[Value],
) -> (Key, Value, Iterator)? {
  let (key, key_end) = match key_parser(bytes, first) {
    Some(parsed) => parsed
    None => return None
  }
  if key_end < first || key_end >= last || bytes[key_end] != b',' {
    return None
  }
  let (value, value_end) = match value_parser(bytes, key_end + 1) {
    Some(parsed) => parsed
    None => return None
  }
  if value_end < key_end + 1 || value_end > last {
    return None
  }
  let mut cursor = value_end
  if cursor < last && bytes[cursor] == b',' {
    cursor = cursor + 1
    while cursor < last && csv_eol_width(bytes, cursor, last) == 0 {
      cursor = cursor + 1
    }
  }
  Some((key, value, cursor))
}

///|
fn contains_only_csv_eols(
  bytes : Bytes,
  first : Iterator,
  last : Iterator,
) -> Bool {
  let mut cursor = first
  while cursor < last {
    let width = csv_eol_width(bytes, cursor, last)
    if width == 0 {
      return false
    }
    cursor = cursor + width
  }
  true
}

///|
fn csv_eol_width(bytes : Bytes, cursor : Iterator, last : Iterator) -> Int32 {
  if cursor >= last {
    return 0
  }
  if bytes[cursor] == b'\n' {
    1
  } else if bytes[cursor] == b'\r' &&
    cursor + 1 < last &&
    bytes[cursor + 1] == b'\n' {
    2
  } else {
    0
  }
}

///|
fn csv_parse_error(
  filename : String,
  contents : Bytes,
  cursor : Iterator,
) -> String {
  let mut line_start = cursor
  while line_start > 0 && contents[line_start - 1] != b'\n' {
    line_start = line_start - 1
  }
  let mut line_end = cursor
  while line_end < contents.length() && contents[line_end] != b'\n' {
    line_end = line_end + 1
  }
  let line = @utf8.decode_lossy(
    Bytes::from_array(contents[line_start:line_end].to_array()),
  )
  let line_number = 1 + count_csv_newlines(contents, cursor)
  "CSV file \{filename} malformed on line \{line_number}:\n \{line}\n"
}

///|
fn count_csv_newlines(contents : Bytes, cursor : Iterator) -> Int32 {
  let mut count = 0
  for index in 0..<cursor {
    if contents[index] == b'\n' {
      count = count + 1
    }
  }
  count
}
