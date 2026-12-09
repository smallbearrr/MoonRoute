// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/query_edge.hpp

///|
pub(all) struct EdgeData {
  mut turn_id : @base.NodeID
  mut shortcut : Bool
  mut weight : @base.EdgeWeight
  mut duration : Int32
  mut forward : UInt32
  mut backward : UInt32
  mut distance : @base.EdgeDistance
}

///|
pub(open) trait EdgeDataSource {
  fn edge_data_id(Self) -> @base.NodeID
  fn edge_data_weight(Self) -> @base.EdgeWeight
  fn edge_data_duration(Self) -> @base.EdgeDuration
  fn edge_data_shortcut(Self) -> Bool
  fn edge_data_forward(Self) -> Bool
  fn edge_data_backward(Self) -> Bool
  fn edge_data_distance(Self) -> @base.EdgeDistance
}

///|
pub fn EdgeData::default() -> EdgeData {
  {
    turn_id: 0,
    shortcut: false,
    weight: @base.to_alias(0),
    duration: 0,
    forward: 0,
    backward: 0,
    distance: @base.to_alias(0.0),
  }
}

///|
pub fn EdgeData::new(
  turn_id : @base.NodeID,
  shortcut : Bool,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  forward : Bool,
  backward : Bool,
) -> EdgeData {
  {
    turn_id,
    shortcut,
    weight,
    duration: @base.from_alias(duration),
    forward: if forward {
      1
    } else {
      0
    },
    backward: if backward {
      1
    } else {
      0
    },
    distance,
  }
}

///|
pub fn[T : EdgeDataSource] EdgeData::from_other(other : T) -> EdgeData {
  {
    turn_id: other.edge_data_id(),
    shortcut: other.edge_data_shortcut(),
    weight: other.edge_data_weight(),
    duration: @base.from_alias(other.edge_data_duration()),
    forward: if other.edge_data_forward() {
      1
    } else {
      0
    },
    backward: if other.edge_data_backward() {
      1
    } else {
      0
    },
    distance: other.edge_data_distance(),
  }
}

///|
pub(all) struct QueryEdge {
  mut source : @base.NodeID
  mut target : @base.NodeID
  mut data : EdgeData
}

///|
pub fn QueryEdge::default() -> QueryEdge {
  {
    source: @base.SPECIAL_NODEID,
    target: @base.SPECIAL_NODEID,
    data: EdgeData::default(),
  }
}

///|
pub fn QueryEdge::new(
  source : @base.NodeID,
  target : @base.NodeID,
  data : EdgeData,
) -> QueryEdge {
  { source, target, data, }
}

///|
pub impl Compare for QueryEdge with fn compare(self, other) {
  if self.source < other.source {
    -1
  } else if self.source > other.source {
    1
  } else if self.target < other.target {
    -1
  } else if self.target > other.target {
    1
  } else {
    0
  }
}

///|
pub impl Eq for QueryEdge with fn equal(self, other) {
  self.source == other.source &&
  self.target == other.target &&
  self.data.weight == other.data.weight &&
  self.data.duration == other.data.duration &&
  self.data.shortcut == other.data.shortcut &&
  self.data.forward == other.data.forward &&
  self.data.backward == other.data.backward &&
  self.data.turn_id == other.data.turn_id &&
  self.data.distance == other.data.distance
}
