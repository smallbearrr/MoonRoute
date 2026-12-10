// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/updater/csv_file_parser.hpp

///|
fn test_csv_integer_parser(
  bytes : Bytes,
  cursor : Iterator,
) -> (Int32, Iterator)? {
  if cursor >= bytes.length() || bytes[cursor] < b'0' || bytes[cursor] > b'9' {
    return None
  }
  Some((bytes[cursor].to_int() - b'0'.to_int(), cursor + 1))
}

///|
fn test_csv_speed_parser(
  bytes : Bytes,
  cursor : Iterator,
) -> (SpeedSource, Iterator)? {
  match test_csv_integer_parser(bytes, cursor) {
    Some((value, next)) =>
      Some(
        (
          SpeedSource::{ speed: value.to_double(), rate: None, source: 0, },
          next,
        ),
      )
    None => None
  }
}

///|
test "CSV parser composes byte cursor parsers and consumes comments and trailing lines" {
  let parser = CSVFilesParser::new(
    0, test_csv_integer_parser, test_csv_speed_parser,
  )
  let bytes : Bytes = b"1,2,note\n3,4\n\n"
  let entries : Array[(Int32, SpeedSource)] = []
  let (ok, cursor) = (parser.parse_fn)(bytes, 0, bytes.length(), entries)
  assert_true(ok)
  assert_eq(cursor, bytes.length())
  assert_eq(entries.length(), 2)
  assert_eq(entries[0].0, 1)
  assert_eq(entries[1].0, 3)
}

///|
test "CSV parser reports the start of a malformed later row" {
  let parser = CSVFilesParser::new(
    0, test_csv_integer_parser, test_csv_speed_parser,
  )
  let bytes : Bytes = b"1,2\nx,4"
  let entries : Array[(Int32, SpeedSource)] = []
  let (ok, cursor) = (parser.parse_fn)(bytes, 0, bytes.length(), entries)
  assert_false(ok)
  assert_eq(cursor, 4)
}

///|
test "CSV parse errors include the filename and one-based line number" {
  let error = csv_parse_error("speeds.csv", b"1,2\nx,4", 4)
  assert_eq(error, "CSV file speeds.csv malformed on line 2:\n x,4\n")
}

///|
test "lookup table searches keys in descending order" {
  let table : LookupTable[Int32, SpeedSource] = {
    lookup: [
      (3, SpeedSource::{ speed: 30.0, rate: None, source: 0, }),
      (1, SpeedSource::{ speed: 10.0, rate: None, source: 0, }),
    ],
  }
  assert_eq(table.get(3).unwrap().speed, 30.0)
  assert_eq(table.get(1).unwrap().speed, 10.0)
  assert_true(table.get(2) is None)
}
