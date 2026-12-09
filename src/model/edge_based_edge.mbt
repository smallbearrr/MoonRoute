// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/edge_based_edge.hpp

///|
#derive(Eq, Compare)
pub(all) struct EdgeData {
  mut turn_id : UInt32
  mut weight : @base.EdgeWeight
  mut distance : @base.EdgeDistance
  mut duration : @base.EdgeDuration
  mut forward : Bool
  mut backward : Bool
}

///|
pub fn EdgeData::new() -> EdgeData {
  {
    turn_id: 0,
    weight: @base.to_alias(0),
    distance: @base.to_alias(0.0),
    duration: @base.to_alias(0),
    forward: false,
    backward: false,
  }
}

///|
pub fn EdgeData::with_values(
  turn_id : UInt32,
  weight : @base.EdgeWeight,
  distance : @base.EdgeDistance,
  duration : @base.EdgeDuration,
  forward : Bool,
  backward : Bool,
) -> EdgeData {
  { turn_id, weight, distance, duration, forward, backward, }
}

///|
pub fn EdgeData::is_unidirectional(self : EdgeData) -> Bool {
  !self.forward || !self.backward
}

///|
pub(all) struct EdgeBasedEdge {
  pub mut source : UInt32
  pub mut target : UInt32
  pub mut data : EdgeData
}

///|
pub fn EdgeBasedEdge::new() -> EdgeBasedEdge {
  { source: 0, target: 0, data: EdgeData::new(), }
}

///|
pub fn EdgeBasedEdge::with_data(
  source : UInt32,
  target : UInt32,
  data : EdgeData,
) -> EdgeBasedEdge {
  { source, target, data, }
}

///|
pub fn EdgeBasedEdge::with_values(
  source : UInt32,
  target : UInt32,
  turn_id : UInt32,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  forward : Bool,
  backward : Bool,
) -> EdgeBasedEdge {
  {
    source,
    target,
    data: EdgeData::with_values(
      turn_id, weight, distance, duration, forward, backward,
    ),
  }
}

///|
pub fn EdgeBasedEdge::less(self : EdgeBasedEdge, other : EdgeBasedEdge) -> Bool {
  if self.source != other.source {
    return self.source < other.source
  }
  if self.target != other.target {
    return self.target < other.target
  }
  if @base.from_alias(self.data.weight) != @base.from_alias(other.data.weight) {
    return @base.from_alias(self.data.weight) <
      @base.from_alias(other.data.weight)
  }
  self.data.is_unidirectional() && !other.data.is_unidirectional()
}
