// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/io.hpp, include/storage/tar.hpp, include/storage/io_config.hpp, src/storage/io_config.cpp, unit_tests/util/io.cpp

///|
fn[T : @io.Bytewise + Eq + Debug] buffer_roundtrip(value : T) -> Unit raise {
  let writer = @io.BufferWriter::new()
  writer.write_from(value)
  let bytes = writer.get_buffer()
  let reader = @io.BufferReader::new(bytes)
  let decoded : T = reader.read_into(width=bytes.length())
  assert_eq(decoded, value)
  assert_eq(reader.get_position(), bytes.length())
}

///|
test "bytewise scalar and array layouts" {
  buffer_roundtrip((0xff : Byte))
  buffer_roundtrip(true)
  buffer_roundtrip(false)
  buffer_roundtrip((0xabcd : UInt16))
  buffer_roundtrip(Int16::from_int(-32768))
  buffer_roundtrip(0xffffffffU)
  buffer_roundtrip(-2147483648)
  buffer_roundtrip(0xffffffffffffffffUL)
  buffer_roundtrip(-9223372036854775808L)
  buffer_roundtrip(1.25F)
  buffer_roundtrip(-0.125)
  buffer_roundtrip([false, true, false])
  buffer_roundtrip([0U, 0x12345678U, 0xffffffffU])
  let fixed : FixedArray[Double] = [1.5, -2.5]
  buffer_roundtrip(fixed)
  let writer = @io.BufferWriter::new()
  writer.write_from(0x0123456789abcdefUL)
  assert_eq(writer.get_buffer(), b"\xef\xcd\xab\x89\x67\x45\x23\x01")
  let reader = @io.BufferReader::new(b"\x01\x00\x00\x00\x02\x00\x00\x00")
  let first : UInt32 = reader.read_into()
  let second : UInt32 = reader.read_into()
  assert_eq(first, 1U)
  assert_eq(second, 2U)
  try {
    let _ : UInt32 = reader.read_into()
    fail("expected end of buffer")
  } catch {
    @base.RuntimeError::RuntimeError(code, _) =>
      assert_eq(code.value(), @base.UnexpectedEndOfFile.value())
    error => raise error
  }
}

///|
test "unit_tests/util/io.cpp::osrm_io/io_data" {
  let path = "test_io.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let values = Array::make(53, 0)
  for index in 0..<values.length() {
    values[index] = index
  }
  let writer = FileWriter::new(path, GenerateFingerprint)
  writer.write_element_count64(values.length().to_uint64())
  writer.write_from(values)
  writer.close()
  let reader = FileReader::new(path, VerifyFingerprint)
  let count = reader.read_element_count64()
  let decoded : Array[Int32] = reader.read_into(count.to_int())
  assert_eq(decoded.length(), values.length())
  assert_eq(decoded, values)
  reader.close()
}

///|
test "unit_tests/util/io.cpp::osrm_io/io_buffered_data" {
  let values = Array::make(53, 0)
  for index in 0..<values.length() {
    values[index] = index
  }
  let writer = BufferWriter::new()
  write_buffer_array(writer, values)
  let decoded : Array[Int32] = []
  read_buffer_array(BufferReader::new(writer.get_buffer()), decoded)
  assert_eq(decoded.length(), values.length())
  assert_eq(decoded, values)
}

///|
test "unit_tests/util/io.cpp::osrm_io/io_nonexistent_file" {
  let path = "non_existent_test_io.tmp"
  try {
    let reader = FileReader::new(path, VerifyFingerprint)
    reader.close()
    fail("expected open failure")
  } catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      assert_eq(code.value(), @base.FileOpenError.value())
      let text = @base.error_descriptions[code.value()] + ": " + message
      assert_true(text.has_prefix("Problem opening file: " + path))
    }
    error => raise error
  }
}

///|
test "unit_tests/util/io.cpp::osrm_io/file_too_small" {
  let path = "file_too_small_test_io.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let values = Array::make(53, 0)
  for index in 0..<values.length() {
    values[index] = index
  }
  let writer = FileWriter::new(path, GenerateFingerprint)
  writer.write_element_count64(values.length().to_uint64())
  writer.write_from(values)
  writer.seek(FingerPrint::get_valid().to_bytes().length().to_int64())
  writer.write_one(100UL)
  writer.close()
  try {
    let reader = FileReader::new(path, VerifyFingerprint)
    defer reader.close()
    let count = reader.read_element_count64()
    let _ : Array[Int32] = reader.read_into(count.to_int())
    fail("expected short read")
  } catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      assert_eq(code.value(), @base.UnexpectedEndOfFile.value())
      let text = @base.error_descriptions[code.value()] + ": " + message
      assert_true(text.has_prefix("Unexpected end of file: " + path))
    }
    error => raise error
  }
}

///|
test "unit_tests/util/io.cpp::osrm_io/io_corrupt_fingerprint" {
  let path = "corrupt_fingerprint_file_test_io.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let values = Array::makei(153, index => index)
  let writer = FileWriter::new(path, HasNoFingerprint)
  writer.write_one(0xDEADBEEFCAFEFACEUL)
  writer.write_element_count64(values.length().to_uint64())
  writer.write_from(values)
  writer.close()
  try {
    let reader = FileReader::new(path, VerifyFingerprint)
    reader.close()
    fail("expected invalid fingerprint")
  } catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      assert_eq(code.value(), @base.InvalidFingerprint.value())
      let text = @base.error_descriptions[code.value()] + ": " + message
      assert_true(
        text.has_prefix("Fingerprint did not match the expected value: " + path),
      )
    }
    error => raise error
  }
}

///|
test "unit_tests/util/io.cpp::osrm_io/io_incompatible_fingerprint" {
  let path = "incompatible_fingerprint_file_test_io.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let values = Array::makei(153, index => index)
  let writer = FileWriter::new(path, HasNoFingerprint)
  writer.write_one(FingerPrint::get_valid())
  writer.write_element_count64(values.length().to_uint64())
  writer.write_from(values)
  writer.seek(5L)
  writer.write_one((@base.VERSION_MAJOR + 1).to_byte())
  writer.close()
  try {
    let reader = FileReader::new(path, VerifyFingerprint)
    reader.close()
    fail("expected invalid fingerprint")
  } catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      assert_eq(code.value(), @base.InvalidFingerprint.value())
      let text = @base.error_descriptions[code.value()] + ": " + message
      assert_true(
        text.has_prefix("Fingerprint did not match the expected value: " + path),
      )
    }
    error => raise error
  }
}

///|
test "file counts seeking streaming and fingerprint preservation" {
  let path = "stream_io_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = @io.FileWriter::new(path, GenerateFingerprint)
  writer.write_element_count64(3UL)
  writer.write_from([0U, 0x80000000U, 0xffffffffU])
  writer.skip(2UL, element_width=4)
  writer.write_one(9U)
  writer.skip_to_beginning()
  writer.write_element_count64(3UL)
  writer.close()
  writer.close()
  let reader = @io.FileReader::new(path, VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  assert_eq(reader.get_size(), 32L)
  assert_eq(reader.read_element_count64(), 3UL)
  let values : Array[UInt32] = reader.read_into(3)
  assert_eq(values, [0U, 0x80000000U, 0xffffffffU])
  reader.skip(2UL, element_width=4)
  let final_value : Array[UInt32] = reader.read_into(1)
  assert_eq(final_value, [9U])
  reader.seek(11L)
  assert_eq(reader.read_vector_size(element_width=4), 3UL)
  reader.seek(19L)
  let streamed : Array[UInt32] = []
  reader.read_streaming(3UL, value => streamed.push(value))
  assert_eq(streamed, values)
  try {
    reader.read_streaming(2UL, (_value : UInt64) => ())
    fail("expected end of file")
  } catch {
    @base.RuntimeError::RuntimeError(code, _) =>
      assert_eq(code.value(), @base.UnexpectedEndOfFile.value())
    error => raise error
  }
}

///|
test "line reads clear destination and handle empty lines" {
  let path = "line_io_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = @io.FileWriter::new(path, HasNoFingerprint)
  writer.write_bytes(b"abc\n\nz"[:])
  writer.close()
  let reader = @io.FileReader::new(path, HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  assert_eq(reader.read_line(0), b"")
  assert_eq(reader.read_line(6), b"abc\x00\x00\x00")
  assert_eq(reader.read_line(3), b"\x00\x00\x00")
  assert_eq(reader.read_line(3), b"z\x00\x00")
}

///|
test "archive streaming errors and empty entries" {
  let path = "stream_tar_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = @io.TarFileWriter::new(path, GenerateFingerprint)
  let mut counter = 0UL
  writer.write_streaming("values", 1000UL, () => {
    let value = counter
    counter = counter + 1UL
    value
  })
  writer.write_bytes_entry("empty", b"")
  writer.write_bytes_entry("odd", b"abc")
  writer.finish()
  writer.finish()
  let reader = @io.TarFileReader::new(path, VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let mut checksum = 0UL
  reader.read_streaming("values", (value : UInt64) => {
    checksum = checksum + value
  })
  assert_eq(checksum, 999UL * 1000UL / 2UL)
  let empty : Array[Byte] = reader.read_into("empty", count=0)
  assert_eq(empty.length(), 0)
  try {
    let _ : Array[UInt64] = reader.read_into("values", count=999)
    fail("expected size mismatch")
  } catch {
    @base.RuntimeError::RuntimeError(code, _) =>
      assert_eq(code.value(), @base.UnexpectedEndOfFile.value())
    error => raise error
  }
  try {
    reader.read_streaming("odd", (_value : UInt32) => ())
    fail("expected unaligned size")
  } catch {
    @base.RuntimeError::RuntimeError(code, _) =>
      assert_eq(code.value(), @base.UnexpectedEndOfFile.value())
    error => raise error
  }
  try {
    let _ = reader.read_entry_bytes("missing")
    fail("expected missing entry")
  } catch {
    @base.RuntimeError::RuntimeError(code, _) =>
      assert_eq(code.value(), @base.FileIOError.value())
    error => raise error
  }
}

///|
test "configuration base paths and file status" {
  let config = @io.IOConfig::new([".required", ".missing"], [".optional"], [
    ".output",
  ])
  config.use_default_output_names("config_test.osm.pbf")
  assert_eq(config.base_path, "config_test")
  assert_eq(config.get_path(".required"), "config_test.required")
  assert_true(config.is_required_configured_input(".required"))
  assert_false(config.is_required_configured_input(".optional"))
  let writer = @io.FileWriter::new(
    config.get_path(".required"),
    HasNoFingerprint,
  )
  writer.write_one(99UL)
  writer.close()
  defer (@sys.fileio_remove("config_test.required") catch { _ => () })
  assert_eq(config.get_missing_files(), ["config_test.missing"])
  assert_false(config.is_valid())
  let (size, regular) = @sys.stat_path("config_test.required")
  assert_eq(size, 8L)
  assert_true(regular)
  let descriptor = @sys.fileio_open(
    "config_test.required", false, false, false, false, false,
  )
  defer (@sys.fileio_close(descriptor) catch { _ => () })
  assert_eq(@sys.fstat_descriptor(descriptor), (8L, true))
  assert_false(@sys.is_regular_file("src/io/testdata"))
  assert_false(@sys.is_regular_file("config_test.required/child"))
  try {
    let _ = config.get_path(".unknown")
    fail("expected unconfigured path error")
  } catch {
    @base.Exception::_ => ()
    error => raise error
  }
}
