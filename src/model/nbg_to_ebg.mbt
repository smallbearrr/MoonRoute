// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/nbg_to_ebg.hpp

///|
#valtype
#derive(Eq, Compare, Debug)
pub(all) struct NBGToEBG {
  u : UInt32
  v : UInt32
  forward_ebg_node : UInt32
  backward_ebg_node : UInt32
}
