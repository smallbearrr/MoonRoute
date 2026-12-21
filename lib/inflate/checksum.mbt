// MoonRoute infrastructure, no OSRM source.

///|
pub fn crc32(crc : UInt32, data : BytesView) -> UInt32 {
  let mut value = crc ^ 0xFFFFFFFF
  for byte in data {
    value = value ^ byte.to_uint()
    for _ in 0..<8 {
      value = if (value & 1U) == 1U {
        (value >> 1) ^ 0xEDB88320U
      } else {
        value >> 1
      }
    }
  }
  value ^ 0xFFFFFFFF
}

///|
pub fn adler32(adler : UInt32, data : BytesView) -> UInt32 {
  let mut a = adler & 0xFFFF
  let mut b = adler >> 16
  // Even for an unreduced seed, after n bytes a <= 65535 + 255*n
  // and b <= 65535*(n+1) + 255*n*(n+1)/2 < 2^32 for n <= 5552.
  let mut start = 0
  while start < data.length() {
    let end = start + (data.length() - start).min(5552)
    for byte in data[start:end] {
      a += byte.to_uint()
      b += a
    }
    a = a % 65521
    b = b % 65521
    start = end
  }
  (b << 16) | a
}

///|
pub fn crc32_combine(crc1 : UInt32, crc2 : UInt32, len2 : Int64) -> UInt32 {
  if len2 <= 0 {
    return crc1
  }
  let odd : Array[UInt32] = Array::make(32, 0U)
  let even : Array[UInt32] = Array::make(32, 0U)
  odd[0] = 0xEDB88320U
  let mut row = 1U
  for n in 1..<32 {
    odd[n] = row
    row = row << 1
  }
  matrix_square(even, odd)
  matrix_square(odd, even)
  let mut remaining = len2
  let mut left = crc1
  while remaining != 0 {
    matrix_square(even, odd)
    if (remaining & 1L) == 1L {
      left = matrix_times(even, left)
    }
    remaining = remaining >> 1
    if remaining == 0 {
      break
    }
    matrix_square(odd, even)
    if (remaining & 1L) == 1L {
      left = matrix_times(odd, left)
    }
    remaining = remaining >> 1
  }
  left ^ crc2
}

///|
fn matrix_times(matrix : Array[UInt32], vector : UInt32) -> UInt32 {
  let mut value = vector
  let mut index = 0
  let mut result = 0U
  while value != 0 {
    if (value & 1U) == 1U {
      result = result ^ matrix[index]
    }
    value = value >> 1
    index += 1
  }
  result
}

///|
fn matrix_square(square : Array[UInt32], matrix : Array[UInt32]) -> Unit {
  for index in 0..<32 {
    square[index] = matrix_times(matrix, matrix[index])
  }
}
