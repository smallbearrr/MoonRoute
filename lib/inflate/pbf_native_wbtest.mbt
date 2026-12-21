// MoonRoute infrastructure, no OSRM source.

///|
// The fixture encodes raw_size followed by zlib_data in every blob.
fn fixture_varint(data : Bytes, start : Int32) -> (Int32, Int32) raise {
  let mut value = 0
  for i in 0..<5 {
    let byte = data[start + i].to_int()
    value = value | ((byte & 127) << (i * 7))
    if byte < 128 {
      return (value, start + i + 1)
    }
  }
  fail("invalid fixture varint")
}

///|
test "compare bit readers on all Monaco PBF zlib blobs" {
  let path = "src/osrm_extract/testdata/monaco.osm.pbf"
  let descriptor = @sys.fileio_open(path, false, false, false, false, false)
  defer @sys.fileio_close(descriptor)
  let (file_size, regular) = @sys.fstat_descriptor(descriptor)
  assert_true(regular)
  let data = Bytes::make(file_size.to_int(), 0)
  assert_eq(@sys.fileio_read(descriptor, data, file_size), file_size)
  let samples : Array[ZlibSample] = []
  let mut offset = 0
  while offset < data.length() {
    let header_size = read_be32(data[:], offset).reinterpret_as_int()
    let blob = offset + 4 + header_size
    assert_eq(data[blob].to_int(), 16)
    let (size, field) = fixture_varint(data, blob + 1)
    assert_eq(data[field].to_int(), 26)
    let (length, start) = fixture_varint(data, field + 1)
    offset = start + length
    samples.push({ stream: data[start:offset], size, })
  }
  assert_eq(samples.length(), 4)
  compare_readers(
    "Monaco",
    samples,
    baseline_accesses=5021655,
    cached_accesses=1758978,
    refills=879489,
  )
}
