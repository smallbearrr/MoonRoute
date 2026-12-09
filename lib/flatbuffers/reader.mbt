// MoonRoute infrastructure, no OSRM source.

///|
pub suberror ReadError {
  ReadError(String)
}

///|
pub struct Table {
  data : BytesView
  at : Int32
}

///|
fn read_u16(data : BytesView, at : Int32) -> UInt16 {
  data[at].to_uint16() | (data[at + 1].to_uint16() << 8)
}

///|
fn read_u32(data : BytesView, at : Int32) -> UInt32 {
  data[at].to_uint() |
  (data[at + 1].to_uint() << 8) |
  (data[at + 2].to_uint() << 16) |
  (data[at + 3].to_uint() << 24)
}

///|
fn read_u64(data : BytesView, at : Int32) -> UInt64 {
  data[at].to_uint64() |
  (data[at + 1].to_uint64() << 8) |
  (data[at + 2].to_uint64() << 16) |
  (data[at + 3].to_uint64() << 24) |
  (data[at + 4].to_uint64() << 32) |
  (data[at + 5].to_uint64() << 40) |
  (data[at + 6].to_uint64() << 48) |
  (data[at + 7].to_uint64() << 56)
}

///|
fn valid_range(
  data : BytesView,
  start : Int32,
  count : Int32,
  size : Int32,
) -> Bool {
  start >= 0 &&
  count >= 0 &&
  size > 0 &&
  start <= data.length() &&
  count <= (data.length() - start) / size
}

///|
fn float_from_bits(bits : UInt32) -> Float {
  let sign = if bits >> 31 == 0 { 1.0 } else { -1.0 }
  let exponent = ((bits >> 23) & 0xff).reinterpret_as_int()
  let fraction = bits & 0x7fffff
  if exponent == 0xff {
    if fraction == 0 {
      Float::from_double(sign * (1.0 / 0.0))
    } else {
      Float::from_double(0.0 / 0.0)
    }
  } else {
    let significand = if exponent == 0 {
      fraction.to_double() / 8388608.0
    } else {
      1.0 + fraction.to_double() / 8388608.0
    }
    let power = if exponent == 0 { -126 } else { exponent - 127 }
    let mut scale = 1.0
    if power > 0 {
      for _ in 0..<power {
        scale *= 2.0
      }
    } else {
      for _ in 0..<(0 - power) {
        scale /= 2.0
      }
    }
    Float::from_double(sign * significand * scale)
  }
}

///|
fn double_from_bits(bits : UInt64) -> Double {
  let sign = if bits >> 63 == 0 { 1.0 } else { -1.0 }
  let exponent = ((bits >> 52) & 0x7ff).reinterpret_as_int64().to_int()
  let fraction = bits & 0x000fffffffffffffUL
  if exponent == 0x7ff {
    if fraction == 0 {
      sign * (1.0 / 0.0)
    } else {
      0.0 / 0.0
    }
  } else {
    let significand = if exponent == 0 {
      fraction.to_double() / 4503599627370496.0
    } else {
      1.0 + fraction.to_double() / 4503599627370496.0
    }
    let power = if exponent == 0 { -1022 } else { exponent - 1023 }
    let mut scale = 1.0
    if power > 0 {
      for _ in 0..<power {
        scale *= 2.0
      }
    } else {
      for _ in 0..<(0 - power) {
        scale /= 2.0
      }
    }
    sign * significand * scale
  }
}

///|
pub fn root_table(data : BytesView) -> Table raise ReadError {
  if data.length() < 4 {
    raise ReadError("buffer is shorter than the root offset")
  }
  let root = read_u32(data, 0).reinterpret_as_int()
  if root < 4 || root + 4 > data.length() {
    raise ReadError("root offset is outside the buffer")
  }
  let back = read_u32(data, root).reinterpret_as_int()
  let vtable = root - back
  if back == 0 || vtable < 0 || vtable + 4 > data.length() {
    raise ReadError("root table has an invalid vtable offset")
  }
  let vtable_size = read_u16(data, vtable).to_int()
  let object_size = read_u16(data, vtable + 2).to_int()
  if vtable_size < 4 ||
    vtable_size % 2 != 0 ||
    vtable + vtable_size > data.length() ||
    object_size < 4 ||
    root + object_size > data.length() {
    raise ReadError("root table has a truncated vtable or object")
  }
  { data, at: root, }
}

///|
fn Table::field(self : Table, slot : Int32) -> Int32? {
  if self.at < 0 || self.at + 4 > self.data.length() {
    return None
  }
  let vtable = self.at - read_u32(self.data, self.at).reinterpret_as_int()
  if vtable < 0 || vtable + 4 > self.data.length() {
    return None
  }
  let vtable_size = read_u16(self.data, vtable).to_int()
  let object_size = read_u16(self.data, vtable + 2).to_int()
  let entry = vtable + 4 + slot * 2
  if slot < 0 ||
    vtable_size < 4 ||
    vtable + vtable_size > self.data.length() ||
    entry + 2 > vtable + vtable_size {
    None
  } else {
    let offset = read_u16(self.data, entry).to_int()
    if offset == 0 {
      None
    } else if object_size < 4 ||
      offset >= object_size ||
      self.at + offset >= self.data.length() {
      None
    } else {
      Some(self.at + offset)
    }
  }
}

///|
pub fn Table::get_bool(self : Table, slot : Int32, default : Bool) -> Bool {
  match self.field(slot) {
    Some(at) => self.data[at] != b'\x00'
    None => default
  }
}

///|
pub fn Table::get_u8(self : Table, slot : Int32, default : Byte) -> Byte {
  match self.field(slot) {
    Some(at) => self.data[at]
    None => default
  }
}

///|
pub fn Table::get_i16(self : Table, slot : Int32, default : Int16) -> Int16 {
  match self.field(slot) {
    Some(at) if at + 2 <= self.data.length() =>
      Int16::reinterpret_from_uint16(read_u16(self.data, at))
    Some(_) => default
    None => default
  }
}

///|
pub fn Table::get_u16(self : Table, slot : Int32, default : UInt16) -> UInt16 {
  match self.field(slot) {
    Some(at) if at + 2 <= self.data.length() => read_u16(self.data, at)
    Some(_) => default
    None => default
  }
}

///|
pub fn Table::get_u32(self : Table, slot : Int32, default : UInt32) -> UInt32 {
  match self.field(slot) {
    Some(at) if at + 4 <= self.data.length() => read_u32(self.data, at)
    Some(_) => default
    None => default
  }
}

///|
pub fn Table::get_u64(self : Table, slot : Int32, default : UInt64) -> UInt64 {
  match self.field(slot) {
    Some(at) if at + 8 <= self.data.length() => read_u64(self.data, at)
    Some(_) => default
    None => default
  }
}

///|
pub fn Table::get_f32(self : Table, slot : Int32, default : Float) -> Float {
  match self.field(slot) {
    Some(at) if at + 4 <= self.data.length() =>
      float_from_bits(read_u32(self.data, at))
    Some(_) => default
    None => default
  }
}

///|
pub fn Table::get_f64(self : Table, slot : Int32, default : Double) -> Double {
  match self.field(slot) {
    Some(at) if at + 8 <= self.data.length() =>
      double_from_bits(read_u64(self.data, at))
    Some(_) => default
    None => default
  }
}

///|
pub fn Table::get_table(self : Table, slot : Int32) -> Table? {
  match self.field(slot) {
    Some(at) if at + 4 <= self.data.length() => {
      let target = at + read_u32(self.data, at).reinterpret_as_int()
      if target >= 0 && target + 4 <= self.data.length() {
        Some({ data: self.data, at: target, })
      } else {
        None
      }
    }
    Some(_) => None
    None => None
  }
}

///|
pub fn Table::get_string(self : Table, slot : Int32) -> String? {
  match self.field(slot) {
    Some(at) if at + 4 <= self.data.length() => {
      let start = at + read_u32(self.data, at).reinterpret_as_int()
      if start < 0 || start + 4 > self.data.length() {
        None
      } else {
        let size = read_u32(self.data, start).reinterpret_as_int()
        if size < 0 || start + 4 + size > self.data.length() {
          None
        } else {
          Some(@utf8.decode_lossy(self.data[start + 4:start + 4 + size]))
        }
      }
    }
    Some(_) => None
    None => None
  }
}

///|
pub fn Table::get_struct_bytes(
  self : Table,
  slot : Int32,
  size : Int32,
) -> Bytes? {
  match self.field(slot) {
    Some(at) if size >= 0 && at + size <= self.data.length() =>
      Some(self.data[at:at + size].to_owned())
    Some(_) => None
    None => None
  }
}

///|
pub fn Table::vector_len(self : Table, slot : Int32) -> Int32 {
  match self.vector_start(slot) {
    Some((_, count)) => count
    None => 0
  }
}

///|
fn Table::vector_start(self : Table, slot : Int32) -> (Int32, Int32)? {
  match self.field(slot) {
    Some(at) => {
      if at + 4 > self.data.length() {
        return None
      }
      let start = at + read_u32(self.data, at).reinterpret_as_int()
      if start < 0 || start + 4 > self.data.length() {
        None
      } else {
        let count = read_u32(self.data, start).reinterpret_as_int()
        if count < 0 {
          None
        } else {
          Some((start + 4, count))
        }
      }
    }
    None => None
  }
}

///|
pub fn Table::vector_u32(self : Table, slot : Int32) -> Array[UInt32] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 4) =>
      Array::makei(count, i => read_u32(self.data, start + i * 4))
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_u8(self : Table, slot : Int32) -> Array[Byte] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 1) =>
      Array::makei(count, i => self.data[start + i])
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_u16(self : Table, slot : Int32) -> Array[UInt16] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 2) =>
      Array::makei(count, i => read_u16(self.data, start + i * 2))
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_u64(self : Table, slot : Int32) -> Array[UInt64] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 8) =>
      Array::makei(count, i => read_u64(self.data, start + i * 8))
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_f32(self : Table, slot : Int32) -> Array[Float] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 4) =>
      Array::makei(count, i => {
        float_from_bits(read_u32(self.data, start + i * 4))
      })
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_f64(self : Table, slot : Int32) -> Array[Double] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 8) =>
      Array::makei(count, i => {
        double_from_bits(read_u64(self.data, start + i * 8))
      })
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_i16(self : Table, slot : Int32) -> Array[Int16] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 2) =>
      Array::makei(count, i => {
        Int16::reinterpret_from_uint16(read_u16(self.data, start + i * 2))
      })
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_bool(self : Table, slot : Int32) -> Array[Bool] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 1) =>
      Array::makei(count, i => self.data[start + i] != b'\x00')
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_tables(self : Table, slot : Int32) -> Array[Table] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 4) =>
      Array::makei(count, i => {
        let at = start + i * 4
        {
          data: self.data,
          at: at + read_u32(self.data, at).reinterpret_as_int(),
        }
      })
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_strings(self : Table, slot : Int32) -> Array[String] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, 4) =>
      Array::makei(count, i => {
        let at = start + i * 4
        let string = at + read_u32(self.data, at).reinterpret_as_int()
        if string < 0 || string + 4 > self.data.length() {
          ""
        } else {
          let length = read_u32(self.data, string).reinterpret_as_int()
          if length < 0 || string + 4 + length > self.data.length() {
            ""
          } else {
            @utf8.decode_lossy(self.data[string + 4:string + 4 + length])
          }
        }
      })
    Some(_) => []
    None => []
  }
}

///|
pub fn Table::vector_struct_bytes(
  self : Table,
  slot : Int32,
  size : Int32,
) -> Array[Bytes] {
  match self.vector_start(slot) {
    Some((start, count)) if valid_range(self.data, start, count, size) =>
      Array::makei(count, i => {
        self.data[start + i * size:start + (i + 1) * size].to_owned()
      })
    Some(_) => []
    None => []
  }
}
