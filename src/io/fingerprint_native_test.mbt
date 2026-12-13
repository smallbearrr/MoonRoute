// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/fingerprint.cpp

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
