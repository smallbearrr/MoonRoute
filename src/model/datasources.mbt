// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/datasources.hpp

///|
pub struct Datasources {
  names : Array[String]
}

///|
pub fn Datasources::new() -> Datasources {
  { names: Array::make(255, ""), }
}

///|

///|
#alias("GetSourceName")
pub fn Datasources::get_source_name(self : Datasources, id : Byte) -> String {
  self.names[id.to_int()]
}

///|

///|
#alias("SetSourceName")
pub fn Datasources::set_source_name(
  self : Datasources,
  id : Byte,
  name : String,
) -> Unit {
  self.names[id.to_int()] = name
}
