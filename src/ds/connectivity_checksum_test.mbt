// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/connectivity_checksum.cpp

///|
test "unit_tests/util/connectivity_checksum.cpp::connectivity_checksum/connectivity_checksum" {
  let checksum = ConnectivityChecksum::new()
  assert_eq(checksum.update_checksum(42), 42)
  checksum.process_bit(true)
  assert_eq(checksum.update_checksum(0), 0x7ebe16cd)
  for _ in 0..<8 {
    checksum.process_bit(true)
  }
  assert_eq(checksum.update_checksum(0), 0x1aab001b)
  checksum.process_byte(1)
  assert_eq(checksum.update_checksum(0), 0x2f7abdf7)
}

///|
test "unit_tests/util/connectivity_checksum.cpp::connectivity_checksum/connectivity_checksum_bytes_bits" {
  let checksum1 = ConnectivityChecksum::new()
  let checksum2 = ConnectivityChecksum::new()
  for
    bit in [
      true, false, true, false, true, false, false, true, true, false, true,
    ] {
    checksum1.process_bit(bit)
  }
  checksum2.process_byte(0xa9)
  checksum2.process_byte(0x05)
  assert_eq(checksum1.update_checksum(0), checksum2.update_checksum(0))
}

///|
test "unit_tests/util/connectivity_checksum.cpp::connectivity_checksum/connectivity_checksum_diff_size" {
  let checksum1 = ConnectivityChecksum::new()
  let checksum2 = ConnectivityChecksum::new()
  let bytes : Array[Byte] = [1, 2, 3, 4, 5]
  for byte in bytes {
    checksum1.process_byte(byte)
  }
  checksum1.process_bit(true)
  checksum2.process_byte(1)
  checksum2.process_byte(2)
  checksum2.process_byte(3)
  ignore(checksum2.update_checksum(0))
  checksum2.process_byte(4)
  checksum2.process_byte(5)
  checksum2.process_bit(true)
  assert_eq(checksum1.update_checksum(0), checksum2.update_checksum(0))
}

///|
test "unit_tests/util/connectivity_checksum.cpp::connectivity_checksum/connectivity_checksum_parallel" {
  let expected = ConnectivityChecksum::new()
  let first = ConnectivityChecksum::new()
  let second = ConnectivityChecksum::new()
  let all_bytes : Array[Byte] = [1, 2, 3, 4, 5]
  for byte in all_bytes {
    expected.process_byte(byte)
  }
  expected.process_bit(true)
  let first_bytes : Array[Byte] = [1, 2, 3]
  for byte in first_bytes {
    first.process_byte(byte)
  }
  second.process_byte(4)
  second.process_byte(5)
  second.process_bit(true)
  let combined = second.update_checksum(first.update_checksum(0))
  assert_eq(expected.update_checksum(0), combined)
}
