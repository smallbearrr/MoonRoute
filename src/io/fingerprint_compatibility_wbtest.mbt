// MoonRoute infrastructure, no OSRM source.

///|
fn dataset_fingerprint_bytes(
  os : Byte,
  endianness : Byte,
  pointer_bytes : Byte,
  minor_version~ : Byte = @base.VERSION_MINOR.to_byte(),
) -> Bytes {
  let bytes = FingerPrint::get_valid().to_bytes().to_array()
  bytes[OS_OFFSET] = os
  bytes[ENDIANNESS_OFFSET] = endianness
  bytes[POINTER_BYTES_OFFSET] = pointer_bytes
  bytes[MINOR_OFFSET] = minor_version
  bytes[CHECKSUM_OFFSET] = fingerprint_checksum(
    Bytes::from_array(bytes[:CHECKSUM_OFFSET])[:],
  )
  Bytes::from_array(bytes[:])
}

///|
fn assert_fingerprint_error(
  bytes : Bytes,
  expected : @base.ErrorCode,
) -> Unit raise {
  try verify_fingerprint("dataset", bytes) catch {
    @base.RuntimeError::RuntimeError(code, _) =>
      assert_eq(code.value(), expected.value())
    error => raise error
  } noraise {
    _ => fail("expected fingerprint verification to fail")
  }
}

///|
test "dataset archives with native and portable fingerprints" {
  let path = "dataset_fingerprint_compatibility.tar"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let host_os = @sys.operating_system()
  let host_supports_portable = match host_os {
    1 | 2 | 3 => true
    _ => false
  }
  let descriptors : Array[(Byte, Byte)] = [(1, 8), (2, 8), (3, 8), (0, 0)]
  for (os, pointer_bytes) in descriptors {
    let fingerprint = dataset_fingerprint_bytes(os, 1, pointer_bytes)
    let writer = TarFileWriter::new(path, HasNoFingerprint)
    writer.write_bytes_entry("osrm_fingerprint.meta", fingerprint)
    writer.write_bytes_entry("payload", b"dataset")
    writer.finish()
    let compatible = @sys.vfs_enabled() ||
      (
        @sys.pointer_bytes() == 8 &&
        @sys.is_little_endian() == Some(true) &&
        (if os == 0 { host_supports_portable } else { host_os == os.to_int() })
      )
    try {
      let reader = TarFileReader::new(path, VerifyFingerprint)
      defer (reader.close() catch { _ => () })
      assert_true(compatible)
      assert_eq(reader.read_entry_bytes("payload"), b"dataset")
    } catch {
      @base.RuntimeError::RuntimeError(code, _) => {
        assert_false(compatible)
        assert_eq(code.value(), @base.IncompatibleFileVersion.value())
      }
      error => raise error
    }
  }
}

///|
test "dataset fingerprints reject different byte order, versions and corrupt checksums" {
  let current = FingerPrint::get_valid().to_bytes()
  let os = current[OS_OFFSET]
  let endianness = current[ENDIANNESS_OFFSET]
  let pointer_bytes = current[POINTER_BYTES_OFFSET]
  let other_endianness : Byte = if endianness == 2 { 1 } else { 2 }
  assert_fingerprint_error(
    dataset_fingerprint_bytes(os, other_endianness, pointer_bytes),
    @base.IncompatibleFileVersion,
  )
  assert_fingerprint_error(
    dataset_fingerprint_bytes(
      os,
      endianness,
      pointer_bytes,
      minor_version=(@base.VERSION_MINOR + 1).to_byte(),
    ),
    @base.IncompatibleFileVersion,
  )
  let corrupt = current.to_array()
  corrupt[CHECKSUM_OFFSET] = corrupt[CHECKSUM_OFFSET] ^ 1
  assert_fingerprint_error(
    Bytes::from_array(corrupt[:]),
    @base.InvalidFingerprint,
  )
}

///|
test "portable writers mark the fixed-width little-endian format" {
  let path = "dataset_fingerprint_writer.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = FileWriter::new(path, GenerateFingerprint)
  writer.close()
  let reader = FileReader::new(path, HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  let written = reader.read_bytes(CHECKSUM_OFFSET + 1)
  if @sys.vfs_enabled() {
    assert_eq(written, dataset_fingerprint_bytes(0, 1, 0))
    verify_fingerprint("legacy dataset", dataset_fingerprint_bytes(0, 1, 4))
  } else {
    assert_eq(written, FingerPrint::get_valid().to_bytes())
  }
}

///|
test "Linux Windows and macOS native descriptors read the portable format" {
  guard FingerPrint::from_bytes(dataset_fingerprint_bytes(0, 1, 0))
    is Some(portable) else {
    fail("expected a portable fingerprint")
  }
  assert_true(portable.is_valid())
  let supported_systems : Array[Byte] = [1, 2, 3]
  for os in supported_systems {
    guard FingerPrint::from_bytes(dataset_fingerprint_bytes(os, 1, 8))
      is Some(reader) else {
      fail("expected a native fingerprint")
    }
    assert_true(reader.is_data_compatible(portable))
    for other_os in supported_systems {
      guard FingerPrint::from_bytes(dataset_fingerprint_bytes(other_os, 1, 8))
        is Some(dataset) else {
        fail("expected a native dataset fingerprint")
      }
      assert_eq(reader.is_data_compatible(dataset), os == other_os)
    }
  }
  let unsupported_descriptors : Array[(Byte, Byte, Byte)] = [
    (1, 2, 8),
    (2, 1, 4),
    (4, 1, 8),
  ]
  for (os, endianness, pointer_bytes) in unsupported_descriptors {
    guard FingerPrint::from_bytes(
        dataset_fingerprint_bytes(os, endianness, pointer_bytes),
      )
      is Some(reader) else {
      fail("expected a native fingerprint")
    }
    assert_false(reader.is_data_compatible(portable))
  }
}
