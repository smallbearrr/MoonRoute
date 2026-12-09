// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/compressed_node_based_graph_edge.hpp

///|
#derive(Eq, Compare, Debug)
pub(all) struct CompressedNodeBasedGraphEdge {
  source : UInt32
  target : UInt32
}
