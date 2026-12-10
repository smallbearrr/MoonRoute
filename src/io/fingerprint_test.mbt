// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/fingerprint.cpp

///|
fn with_abi(
  os : Byte,
  endianness : Byte,
  pointer_bytes : Byte,
) -> @io.FingerPrint raise {
  let bytes = @io.FingerPrint::get_valid().to_bytes().to_array()
  bytes[7] = os
  bytes[8] = endianness
  bytes[9] = pointer_bytes
  let mut checksum = 0
  for byte in bytes[:10] {
    checksum = checksum ^ byte.to_int()
    for _ in 0..<8 {
      checksum = if (checksum & 0x80) != 0 {
        ((checksum << 1) ^ 0x07) & 0xff
      } else {
        (checksum << 1) & 0xff
      }
    }
  }
  bytes[10] = checksum.to_byte()
  match @io.FingerPrint::from_bytes(Bytes::from_array(bytes[:])) {
    Some(value) => value
    None => fail("invalid descriptor width")
  }
}

///|
test "unit_tests/util/fingerprint.cpp::fingerprint/valid_fingerprint_describes_current_platform" {
  let fp = @io.FingerPrint::get_valid()
  assert_true(fp.is_valid())
  assert_true(fp.is_data_compatible(fp))
  assert_true(fp.is_abi_compatible(fp))
  assert_eq(fp.get_major_version(), @base.VERSION_MAJOR)
  assert_eq(fp.get_minor_version(), @base.VERSION_MINOR)
  assert_eq(fp.get_patch_version(), @base.VERSION_PATCH)
  assert_true(fp.get_operating_system() != @io.Unknown)
  assert_eq(fp.get_pointer_bytes(), @sys.pointer_bytes())
  assert_true(fp.get_operating_system_string() != "unknown")
  assert_true(fp.get_endianness_string() != "unknown-endian")
}

///|
test "unit_tests/util/fingerprint.cpp::fingerprint/abi_mismatch_breaks_compatibility" {
  let current = @io.FingerPrint::get_valid()
  let raw = current.to_bytes()
  let os = raw[7]
  let endian = raw[8]
  let pointer = raw[9]
  let same = with_abi(os, endian, pointer)
  assert_true(same.is_valid())
  assert_true(current.is_abi_compatible(same))
  assert_true(current.is_data_compatible(same))
  let other_os = with_abi(if os == 1 { 2 } else { 1 }, endian, pointer)
  assert_true(other_os.is_valid())
  assert_false(current.is_abi_compatible(other_os))
  assert_false(current.is_data_compatible(other_os))
  let other_endian = with_abi(os, if endian == 1 { 2 } else { 1 }, pointer)
  assert_false(current.is_abi_compatible(other_endian))
  assert_false(current.is_data_compatible(other_endian))
  let other_pointer = with_abi(os, endian, if pointer == 8 { 4 } else { 8 })
  assert_false(current.is_abi_compatible(other_pointer))
  assert_false(current.is_data_compatible(other_pointer))
}

///|
test "unit_tests/util/fingerprint.cpp::fingerprint/operating_system_string_covers_all_values" {
  let raw = @io.FingerPrint::get_valid().to_bytes()
  let cases : Array[(Byte, String)] = [
    (0, "unknown"),
    (1, "Linux"),
    (2, "Windows"),
    (3, "macOS"),
    (4, "FreeBSD"),
    (255, "other"),
    (100, "unknown"),
  ]
  for (value, text) in cases {
    let fp = with_abi(value, raw[8], raw[9])
    assert_eq(fp.get_operating_system_string(), text)
    assert_eq(fp.to_bytes()[7], value)
  }
}

///|
test "unit_tests/util/fingerprint.cpp::fingerprint/endianness_string_covers_all_values" {
  let raw = @io.FingerPrint::get_valid().to_bytes()
  let cases : Array[(Byte, String)] = [
    (0, "unknown-endian"),
    (1, "little-endian"),
    (2, "big-endian"),
    (99, "unknown-endian"),
  ]
  for (value, text) in cases {
    let fp = with_abi(raw[7], value, raw[9])
    assert_eq(fp.get_endianness_string(), text)
  }
}

///|
test "unit_tests/util/fingerprint.cpp::fingerprint/accessors_reflect_patched_descriptor" {
  let fp = with_abi(2, 2, 4)
  assert_true(fp.get_operating_system() == @io.Windows)
  assert_eq(fp.get_pointer_bytes(), 4)
  assert_eq(fp.get_endianness_string(), "big-endian")
}

///|
test "unit_tests/util/fingerprint.cpp::fingerprint/io_reader_rejects_foreign_abi" {
  let file = "foreign_abi_io.tmp"
  defer (@sys.fileio_remove(file) catch { _ => () })
  let raw = @io.FingerPrint::get_valid().to_bytes()
  let foreign = with_abi(if raw[7] == 1 { 2 } else { 1 }, raw[8], raw[9])
  let out = @io.FileWriter::new(file, HasNoFingerprint)
  out.write_one(foreign)
  out.close()
  try {
    let reader = @io.FileReader::new(file, VerifyFingerprint)
    reader.close()
    fail("Reader should have rejected the foreign-ABI fingerprint")
  } catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      assert_eq(code.value(), @base.IncompatibleFileVersion.value())
      assert_true(message.contains("was prepared on"))
      assert_true(message.contains("not portable across platforms"))
    }
    error => raise error
  }
}

///|
test "unit_tests/util/fingerprint.cpp::fingerprint/tar_reader_rejects_foreign_abi" {
  let file = "foreign_abi_tar.tmp"
  defer (@sys.fileio_remove(file) catch { _ => () })
  let raw = @io.FingerPrint::get_valid().to_bytes()
  let foreign = with_abi(if raw[7] == 1 { 2 } else { 1 }, raw[8], raw[9])
  let out = @io.TarFileWriter::new(file, HasNoFingerprint)
  out.write_one("osrm_fingerprint.meta", foreign)
  out.finish()
  try {
    let reader = @io.TarFileReader::new(file, VerifyFingerprint)
    reader.close()
    fail("Reader should have rejected the foreign-ABI fingerprint")
  } catch {
    @base.RuntimeError::RuntimeError(code, message) => {
      assert_eq(code.value(), @base.IncompatibleFileVersion.value())
      assert_true(message.contains("was prepared on"))
      assert_true(message.contains("not portable across platforms"))
    }
    error => raise error
  }
}
