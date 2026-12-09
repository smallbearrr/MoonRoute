// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/map_matching/sub_matching.hpp

///|
pub(all) struct SubMatching {
  mut nodes : Array[@engine_types.PhantomNode]
  mut indices : Array[UInt32]
  mut alternatives_count : Array[UInt32]
  mut confidence : Double
}
