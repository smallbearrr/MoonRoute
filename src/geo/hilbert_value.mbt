// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/hilbert_value.hpp

///|
pub fn hilbert_to_linear(
  n : Int32,
  input_width : Int32,
  x : UInt32,
  y : UInt32,
) -> UInt64 {
  let mut x = x
  let mut y = y
  let mut state = 0U
  let mut result = 0UL
  for _ in 0..<n {
    let shift_to_msb = input_width - 1
    let xi = (x >> shift_to_msb) & 1U
    let yi = (y >> shift_to_msb) & 1U
    x = x << 1
    y = y << 1
    let row = (4U * state) | (2U * xi) | yi
    let shift = (2U * row).to_int()
    result = (result << 2) | ((0x361E9CB4U >> shift) & 3U).to_uint64()
    state = (0x8FE65831U >> shift) & 3U
  }
  result
}

///|
pub fn get_hilbert_code(coordinate : Coordinate) -> UInt64 {
  let x = (coordinate.lon.0 + 180_000_000).to_uint()
  let y = (coordinate.lat.0 + 90_000_000).to_uint()
  hilbert_to_linear(32, 32, x, y)
}
