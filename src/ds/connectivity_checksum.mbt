// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/connectivity_checksum.hpp

///|
pub struct ConnectivityChecksum {
  buffer : Array[UInt32]
  mut checksum : UInt32
  mut length : UInt64
  mut byte_number : Int32
  mut bit_number : Int32
}

///|
pub fn ConnectivityChecksum::new() -> ConnectivityChecksum {
  {
    buffer: Array::make(64, 0),
    checksum: 0,
    length: 0,
    byte_number: 0,
    bit_number: 0,
  }
}

///|
fn crc32_update(crc : UInt32, bytes : ArrayView[UInt32]) -> UInt32 {
  let mut value = crc ^ 0xffffffff
  for byte in bytes {
    value = value ^ byte
    for _ in 0..<8 {
      value = if (value & 1) == 1 {
        (value >> 1) ^ 0xedb88320
      } else {
        value >> 1
      }
    }
  }
  value ^ 0xffffffff
}

///|
fn gf2_matrix_times(matrix : FixedArray[UInt32], vector : UInt32) -> UInt32 {
  let mut value = vector
  let mut result : UInt32 = 0
  let mut index = 0
  while value != 0 {
    if (value & 1) == 1 {
      result = result ^ matrix[index]
    }
    value = value >> 1
    index += 1
  }
  result
}

///|
fn gf2_matrix_square(
  square : FixedArray[UInt32],
  matrix : FixedArray[UInt32],
) -> Unit {
  for index in 0..<32 {
    square[index] = gf2_matrix_times(matrix, matrix[index])
  }
}

///|
fn crc32_combine(first : UInt32, second : UInt32, length : UInt64) -> UInt32 {
  if length == 0 {
    return first
  }
  let odd : FixedArray[UInt32] = FixedArray::make(32, 0)
  let even : FixedArray[UInt32] = FixedArray::make(32, 0)
  odd[0] = 0xedb88320
  let mut row : UInt32 = 1
  for index in 1..<32 {
    odd[index] = row
    row = row << 1
  }
  gf2_matrix_square(even, odd)
  gf2_matrix_square(odd, even)
  let mut crc = first
  let mut remaining = length
  while remaining != 0 {
    gf2_matrix_square(even, odd)
    if (remaining & 1) == 1 {
      crc = gf2_matrix_times(even, crc)
    }
    remaining = remaining >> 1
    if remaining == 0 {
      break
    }
    gf2_matrix_square(odd, even)
    if (remaining & 1) == 1 {
      crc = gf2_matrix_times(odd, crc)
    }
    remaining = remaining >> 1
  }
  crc ^ second
}

///|
fn ConnectivityChecksum::flush_bytes(self : ConnectivityChecksum) -> Unit {
  if self.byte_number >= self.buffer.length() {
    self.checksum = crc32_update(self.checksum, self.buffer[:])
    self.byte_number = 0
  }
}

///|
pub fn ConnectivityChecksum::process_byte(
  self : ConnectivityChecksum,
  byte : Byte,
) -> Unit {
  if self.bit_number > 0 {
    self.bit_number = 0
    self.byte_number += 1
    self.length += 1
  }
  self.flush_bytes()
  self.buffer[self.byte_number] = byte.to_uint()
  self.byte_number += 1
  self.length += 1
  self.flush_bytes()
  self.buffer[self.byte_number] = 0
}

///|
pub fn ConnectivityChecksum::process_bit(
  self : ConnectivityChecksum,
  bit : Bool,
) -> Unit {
  let bit_value : UInt32 = if bit { 1 } else { 0 }
  self.buffer[self.byte_number] = (
      (self.buffer[self.byte_number] << 1) | bit_value
    ) &
    255
  self.bit_number += 1
  if self.bit_number >= 8 {
    self.bit_number = 0
    self.byte_number += 1
    self.length += 1
    self.flush_bytes()
    self.buffer[self.byte_number] = 0
  }
}

///|
pub fn ConnectivityChecksum::update_checksum(
  self : ConnectivityChecksum,
  current : UInt32,
) -> UInt32 {
  if self.bit_number > 0 {
    self.byte_number += 1
    self.length += 1
  }
  self.checksum = crc32_update(self.checksum, self.buffer[:self.byte_number])
  self.checksum = crc32_combine(current, self.checksum, self.length)
  self.length = 0
  self.byte_number = 0
  self.bit_number = 0
  self.buffer[0] = 0
  self.checksum
}
