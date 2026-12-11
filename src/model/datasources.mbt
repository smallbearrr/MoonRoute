// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/datasources.hpp

///|
pub struct Datasources {
  lengths : Array[UInt32]
  names : Array[Byte]
}

///|
pub fn Datasources::new() -> Datasources {
  { lengths: Array::make(255, 0U), names: Array::make(255 * 255, 0), }
}

///|

///|
#alias("GetSourceName")
pub fn Datasources::get_source_name(self : Datasources, id : Byte) -> String {
  let index = id.to_int()
  let start = index * 255
  let name = Bytes::from_array(
    self.names[start:start + self.lengths[index].reinterpret_as_int()],
  )
  @utf8.decode_lossy(name[:], ignore_bom=true)
}

///|

///|
#alias("SetSourceName")
pub fn Datasources::set_source_name(
  self : Datasources,
  id : Byte,
  name : String,
) -> Unit {
  let index = id.to_int()
  let encoded = @utf8.encode(name)
  let count = encoded.length().min(255)
  self.lengths[index] = count.reinterpret_as_uint()
  let start = index * 255
  for offset in 0..<count {
    self.names[start + offset] = encoded[offset]
  }
}
