// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor_graph.hpp

///|
pub(all) struct ContractorEdgeData {
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  id : @base.NodeID
  original_edges : UInt32
  shortcut : Bool
  forward : Bool
  backward : Bool
}

///|
pub fn ContractorEdgeData::default() -> ContractorEdgeData {
  {
    weight: @base.to_alias(0),
    duration: @base.to_alias(0),
    distance: @base.to_alias(0.0),
    id: 0,
    original_edges: 0,
    shortcut: false,
    forward: false,
    backward: false,
  }
}

///|
pub fn ContractorEdgeData::new(
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  original_edges : UInt32,
  id : @base.NodeID,
  shortcut : Bool,
  forward : Bool,
  backward : Bool,
) -> ContractorEdgeData {
  let maximum_original_edges = (1U << 29) - 1U
  {
    weight,
    duration,
    distance,
    id,
    original_edges: if original_edges > maximum_original_edges {
      maximum_original_edges
    } else {
      original_edges
    },
    shortcut,
    forward,
    backward,
  }
}

///|
pub type ContractorGraph = @ds.DynamicGraph[ContractorEdgeData]

///|
pub type ContractorEdge = @ds.InputEdge[ContractorEdgeData]
