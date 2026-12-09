// MoonRoute infrastructure, no OSRM source.

///|
pub(all) struct Offset {
  pos : UInt32
}

///|
struct FieldValue {
  slot : Int32
  at : Int32
}

///|
struct VtableEntry {
  bytes : Array[Byte]
  pos : UInt32
}

///|
fn u32_bytes(value : UInt32) -> Bytes {
  Bytes::from_array(
    [
      value.to_byte(),
      (value >> 8).to_byte(),
      (value >> 16).to_byte(),
      (value >> 24).to_byte(),
    ][:],
  )
}

///|
fn u64_bytes(value : UInt64) -> Bytes {
  Bytes::from_array(
    Array::makei(8, index => (value >> (index * 8)).to_byte())[:],
  )
}

///|
fn u16_bytes(value : UInt16) -> Bytes {
  Bytes::from_array([value.to_byte(), (value >> 8).to_byte()][:])
}

///|
fn i16_bytes(value : Int16) -> Bytes {
  u16_bytes(value.reinterpret_as_uint16())
}

///|
pub struct Builder {
  mut data : Array[Byte]
  mut fields : Array[FieldValue]
  mut vtables : Array[VtableEntry]
  mut object_start : Int32
  mut min_align : Int32
  mut force : Bool
  mut finished : Bool
}

///|
pub fn Builder::new(initial_size? : Int32) -> Builder {
  let data : Array[Byte] = match initial_size {
    Some(size) if size > 0 => {
      let allocated = Array::make(size, b'\x00')
      allocated.clear()
      allocated
    }
    _ => []
  }
  {
    data,
    fields: [],
    vtables: [],
    object_start: 0,
    min_align: 1,
    force: false,
    finished: false,
  }
}

///|
fn Builder::prepend_byte(self : Builder, byte : Byte) -> Unit {
  self.data.insert(0, byte)
}

///|
fn Builder::prepend_bytes(self : Builder, bytes : Bytes) -> Unit {
  for i in 0..<bytes.length() {
    self.data.insert(i, bytes[i])
  }
}

///|
fn Builder::pad(self : Builder, count : Int32) -> Unit {
  for _ in 0..<count {
    self.data.insert(0, 0)
  }
}

///|
fn Builder::align(self : Builder, size : Int32, extra : Int32) -> Unit {
  if size > self.min_align {
    self.min_align = size
  }
  let padding = (size - (self.data.length() + extra) % size) % size
  self.pad(padding)
}

///|
fn Builder::scalar(self : Builder, bytes : Bytes, alignment : Int32) -> Unit {
  self.align(alignment, bytes.length())
  self.prepend_bytes(bytes)
}

///|
fn Builder::offset_value(self : Builder, target : Offset) -> Unit {
  self.align(4, 4)
  let value = self.data.length().reinterpret_as_uint() - target.pos + 4
  self.prepend_bytes(u32_bytes(value))
}

///|
pub fn Builder::reset(self : Builder) -> Unit {
  self.data = []
  self.fields = []
  self.vtables = []
  self.object_start = 0
  self.min_align = 1
  self.force = false
  self.finished = false
}

///|
pub fn Builder::force_defaults(self : Builder, value : Bool) -> Unit {
  self.force = value
}

///|
pub fn Builder::create_string(self : Builder, value : String) -> Offset {
  let bytes = @utf8.encode(value[:])
  self.align(4, bytes.length() + 5)
  self.prepend_byte(0)
  let mut i = bytes.length() - 1
  while i >= 0 {
    self.prepend_byte(bytes[i])
    i = i - 1
  }
  self.prepend_bytes(u32_bytes(bytes.length().reinterpret_as_uint()))
  { pos: self.data.length().reinterpret_as_uint(), }
}

///|
fn Builder::create_vector_raw(
  self : Builder,
  values : Array[Bytes],
  element_size : Int32,
  alignment : Int32,
) -> Offset {
  self.align(4, values.length() * element_size)
  self.align(alignment, values.length() * element_size)
  let mut i = values.length() - 1
  while i >= 0 {
    self.prepend_bytes(values[i])
    i = i - 1
  }
  self.prepend_bytes(u32_bytes(values.length().reinterpret_as_uint()))
  { pos: self.data.length().reinterpret_as_uint(), }
}

///|
pub fn Builder::create_vector_bool(
  self : Builder,
  values : Array[Bool],
) -> Offset {
  let bytes = values.map(value => if value { b'\x01' } else { b'\x00' })
  self.create_vector_raw(
    bytes.map(value => Bytes::from_array([value][:])),
    1,
    1,
  )
}

///|
pub fn Builder::create_vector_u8(
  self : Builder,
  values : Array[Byte],
) -> Offset {
  self.create_vector_raw(
    values.map(value => Bytes::from_array([value][:])),
    1,
    1,
  )
}

///|
pub fn Builder::create_vector_i16(
  self : Builder,
  values : Array[Int16],
) -> Offset {
  self.create_vector_raw(values.map(value => i16_bytes(value)), 2, 2)
}

///|
pub fn Builder::create_vector_u16(
  self : Builder,
  values : Array[UInt16],
) -> Offset {
  self.create_vector_raw(values.map(value => u16_bytes(value)), 2, 2)
}

///|
pub fn Builder::create_vector_u32(
  self : Builder,
  values : Array[UInt32],
) -> Offset {
  self.create_vector_raw(values.map(value => u32_bytes(value)), 4, 4)
}

///|
pub fn Builder::create_vector_u64(
  self : Builder,
  values : Array[UInt64],
) -> Offset {
  self.create_vector_raw(values.map(u64_bytes), 8, 8)
}

///|
pub fn Builder::create_vector_f32(
  self : Builder,
  values : Array[Float],
) -> Offset {
  self.create_vector_raw(values.map(value => value.to_le_bytes()), 4, 4)
}

///|
pub fn Builder::create_vector_f64(
  self : Builder,
  values : Array[Double],
) -> Offset {
  self.create_vector_raw(values.map(value => value.to_le_bytes()), 8, 8)
}

///|
pub fn Builder::create_vector_offsets(
  self : Builder,
  values : Array[Offset],
) -> Offset {
  self.align(4, values.length() * 4 + 4)
  let mut i = values.length() - 1
  while i >= 0 {
    self.offset_value(values[i])
    i = i - 1
  }
  self.prepend_bytes(u32_bytes(values.length().reinterpret_as_uint()))
  { pos: self.data.length().reinterpret_as_uint(), }
}

///|
pub fn Builder::create_vector_structs(
  self : Builder,
  count : Int32,
  struct_size : Int32,
  align : Int32,
  write : (Int32, FixedArray[Byte], Int32) -> Unit,
) -> Offset {
  let bytes = FixedArray::make(count * struct_size, b'\x00')
  for i in 0..<count {
    write(i, bytes, i * struct_size)
  }
  self.align(4, count * struct_size)
  self.align(align, count * struct_size)
  let mut i = bytes.length() - 1
  while i >= 0 {
    self.prepend_byte(bytes[i])
    i = i - 1
  }
  self.prepend_bytes(u32_bytes(count.reinterpret_as_uint()))
  { pos: self.data.length().reinterpret_as_uint(), }
}

///|
pub fn Builder::start_table(self : Builder) -> Unit {
  self.fields = []
  self.object_start = self.data.length()
}

///|
fn Builder::add_scalar(
  self : Builder,
  slot : Int32,
  bytes : Bytes,
  alignment : Int32,
  is_default : Bool,
) -> Unit {
  if self.force || !is_default {
    self.scalar(bytes, alignment)
    self.fields.push({ slot, at: self.data.length(), })
  }
}

///|
pub fn Builder::add_bool(
  self : Builder,
  slot : Int32,
  value : Bool,
  default : Bool,
) -> Unit {
  self.add_scalar(
    slot,
    Bytes::from_array([if value { b'\x01' } else { b'\x00' }][:]),
    1,
    value == default,
  )
}

///|
pub fn Builder::add_u8(
  self : Builder,
  slot : Int32,
  value : Byte,
  default : Byte,
) -> Unit {
  self.add_scalar(slot, Bytes::from_array([value][:]), 1, value == default)
}

///|
pub fn Builder::add_i16(
  self : Builder,
  slot : Int32,
  value : Int16,
  default : Int16,
) -> Unit {
  self.add_scalar(slot, i16_bytes(value), 2, value == default)
}

///|
pub fn Builder::add_u16(
  self : Builder,
  slot : Int32,
  value : UInt16,
  default : UInt16,
) -> Unit {
  self.add_scalar(slot, u16_bytes(value), 2, value == default)
}

///|
pub fn Builder::add_u32(
  self : Builder,
  slot : Int32,
  value : UInt32,
  default : UInt32,
) -> Unit {
  self.add_scalar(slot, u32_bytes(value), 4, value == default)
}

///|
pub fn Builder::add_u64(
  self : Builder,
  slot : Int32,
  value : UInt64,
  default : UInt64,
) -> Unit {
  self.add_scalar(slot, u64_bytes(value), 8, value == default)
}

///|
pub fn Builder::add_f32(
  self : Builder,
  slot : Int32,
  value : Float,
  default : Float,
) -> Unit {
  self.add_scalar(slot, value.to_le_bytes(), 4, value == default)
}

///|
pub fn Builder::add_f64(
  self : Builder,
  slot : Int32,
  value : Double,
  default : Double,
) -> Unit {
  self.add_scalar(slot, value.to_le_bytes(), 8, value == default)
}

///|
pub fn Builder::add_offset(
  self : Builder,
  slot : Int32,
  value : Offset,
) -> Unit {
  if value.pos != 0 {
    self.offset_value(value)
    self.fields.push({ slot, at: self.data.length(), })
  }
}

///|
pub fn Builder::add_struct(
  self : Builder,
  slot : Int32,
  bytes : BytesView,
  alignment : Int32,
) -> Unit {
  self.align(alignment, bytes.length())
  let mut i = bytes.length() - 1
  while i >= 0 {
    self.prepend_byte(bytes[i])
    i = i - 1
  }
  self.fields.push({ slot, at: self.data.length(), })
}

///|
pub fn Builder::end_table(self : Builder) -> Offset {
  self.align(4, 4)
  self.prepend_bytes(u32_bytes(0))
  let object_size = self.data.length() - self.object_start
  let mut slots = 0
  for field in self.fields {
    if field.slot + 1 > slots {
      slots = field.slot + 1
    }
  }
  let entries = Array::make(slots, 0)
  for field in self.fields {
    entries[field.slot] = self.data.length() - field.at
  }
  let vtable : Array[Byte] = []
  let put_u16 = fn(value : Int32) {
    vtable.push(value.to_byte())
    vtable.push((value >> 8).to_byte())
  }
  let mut last = entries.length()
  while last > 0 && entries[last - 1] == 0 {
    last -= 1
  }
  put_u16(last * 2 + 4)
  put_u16(object_size)
  for i in 0..<last {
    put_u16(entries[i])
  }
  let vtable_size = vtable.length()
  let mut shared_pos : UInt32? = None
  for entry in self.vtables {
    if entry.bytes.length() == vtable.length() {
      let mut same = true
      for i in 0..<vtable.length() {
        if entry.bytes[i] != vtable[i] {
          same = false
        }
      }
      if same {
        shared_pos = Some(entry.pos)
      }
    }
  }
  let (offset_at, relative_offset) = match shared_pos {
    Some(pos) =>
      (
        0,
        -(self.data.length().reinterpret_as_uint() - pos).reinterpret_as_int(),
      )
    None => {
      let mut i = vtable_size - 1
      while i >= 0 {
        self.prepend_byte(vtable[i])
        i = i - 1
      }
      self.vtables.push({
        bytes: vtable,
        pos: self.data.length().reinterpret_as_uint(),
      })
      (vtable_size, vtable_size)
    }
  }
  let replacement = u32_bytes(relative_offset.reinterpret_as_uint())
  for i in 0..<4 {
    self.data[offset_at + i] = replacement[i]
  }
  { pos: (self.data.length() - offset_at).reinterpret_as_uint(), }
}

///|
pub fn Builder::finish(self : Builder, root : Offset) -> Unit {
  self.align(self.min_align, 4)
  self.offset_value(root)
  self.finished = true
}

///|
pub fn Builder::finished_size(self : Builder) -> Int32 {
  self.data.length()
}

///|
pub fn Builder::finished_bytes(self : Builder) -> Bytes {
  Bytes::from_array(self.data[:])
}
