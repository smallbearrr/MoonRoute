// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/phantom_node.hpp

///|
pub(all) struct PhantomNode {
  mut forward_segment_id : @base.SegmentID
  mut reverse_segment_id : @base.SegmentID
  mut forward_weight : @base.EdgeWeight
  mut reverse_weight : @base.EdgeWeight
  mut forward_weight_offset : @base.EdgeWeight
  mut reverse_weight_offset : @base.EdgeWeight
  mut forward_distance : @base.EdgeDistance
  mut reverse_distance : @base.EdgeDistance
  mut forward_distance_offset : @base.EdgeDistance
  mut reverse_distance_offset : @base.EdgeDistance
  mut forward_duration : @base.EdgeDuration
  mut reverse_duration : @base.EdgeDuration
  mut forward_duration_offset : @base.EdgeDuration
  mut reverse_duration_offset : @base.EdgeDuration
  mut approach_weight : @base.EdgeWeight
  mut approach_duration : @base.EdgeDuration
  mut approach_distance : @base.EdgeDistance
  mut component : @base.ComponentID
  mut location : @geo.Coordinate
  mut input_location : @geo.Coordinate
  mut fwd_segment_position : UInt16
  mut is_valid_forward_source : Bool
  mut is_valid_forward_target : Bool
  mut is_valid_reverse_source : Bool
  mut is_valid_reverse_target : Bool
  mut bearing : UInt16
}

///|
pub impl Eq for PhantomNode with fn equal(self, other) {
  self.location == other.location
}

///|
pub fn PhantomNode::new() -> PhantomNode {
  {
    forward_segment_id: @base.SegmentID::new(@base.SPECIAL_SEGMENTID, false),
    reverse_segment_id: @base.SegmentID::new(@base.SPECIAL_SEGMENTID, false),
    forward_weight: @base.invalid_edge_weight,
    reverse_weight: @base.invalid_edge_weight,
    forward_weight_offset: @base.to_alias(0),
    reverse_weight_offset: @base.to_alias(0),
    forward_distance: @base.invalid_edge_distance,
    reverse_distance: @base.invalid_edge_distance,
    forward_distance_offset: @base.to_alias(0.0F),
    reverse_distance_offset: @base.to_alias(0.0F),
    forward_duration: @base.maximal_edge_duration,
    reverse_duration: @base.maximal_edge_duration,
    forward_duration_offset: @base.to_alias(0),
    reverse_duration_offset: @base.to_alias(0),
    approach_weight: @base.to_alias(0),
    approach_duration: @base.to_alias(0),
    approach_distance: @base.to_alias(0.0F),
    component: @base.ComponentID::{
      id: @base.INVALID_COMPONENTID,
      is_tiny: false,
    },
    location: @geo.Coordinate::new(
      @geo.FixedLongitude(-2147483648),
      @geo.FixedLatitude(-2147483648),
    ),
    input_location: @geo.Coordinate::new(
      @geo.FixedLongitude(-2147483648),
      @geo.FixedLatitude(-2147483648),
    ),
    fwd_segment_position: 0,
    is_valid_forward_source: false,
    is_valid_forward_target: false,
    is_valid_reverse_source: false,
    is_valid_reverse_target: false,
    bearing: 0,
  }
}

///|
pub fn PhantomNode::from_segment_data(
  source_forward_segment_id : @base.SegmentID,
  source_reverse_segment_id : @base.SegmentID,
  component : @base.ComponentID,
  forward_weight : @base.EdgeWeight,
  reverse_weight : @base.EdgeWeight,
  forward_weight_offset : @base.EdgeWeight,
  reverse_weight_offset : @base.EdgeWeight,
  forward_distance : @base.EdgeDistance,
  reverse_distance : @base.EdgeDistance,
  forward_distance_offset : @base.EdgeDistance,
  reverse_distance_offset : @base.EdgeDistance,
  forward_duration : @base.EdgeDuration,
  reverse_duration : @base.EdgeDuration,
  forward_duration_offset : @base.EdgeDuration,
  reverse_duration_offset : @base.EdgeDuration,
  is_valid_forward_source : Bool,
  is_valid_forward_target : Bool,
  is_valid_reverse_source : Bool,
  is_valid_reverse_target : Bool,
  location : @geo.Coordinate,
  input_location : @geo.Coordinate,
  fwd_segment_position : UInt16,
  bearing : UInt16,
) -> PhantomNode {
  let node = PhantomNode::new()
  node.forward_segment_id = source_forward_segment_id
  node.reverse_segment_id = source_reverse_segment_id
  node.component = component
  node.forward_weight = forward_weight
  node.reverse_weight = reverse_weight
  node.forward_weight_offset = forward_weight_offset
  node.reverse_weight_offset = reverse_weight_offset
  node.forward_distance = forward_distance
  node.reverse_distance = reverse_distance
  node.forward_distance_offset = forward_distance_offset
  node.reverse_distance_offset = reverse_distance_offset
  node.forward_duration = forward_duration
  node.reverse_duration = reverse_duration
  node.forward_duration_offset = forward_duration_offset
  node.reverse_duration_offset = reverse_duration_offset
  node.is_valid_forward_source = is_valid_forward_source
  node.is_valid_forward_target = is_valid_forward_target
  node.is_valid_reverse_source = is_valid_reverse_source
  node.is_valid_reverse_target = is_valid_reverse_target
  node.location = location
  node.input_location = input_location
  node.fwd_segment_position = fwd_segment_position
  node.bearing = bearing
  node
}

///|
pub fn PhantomNode::get_forward_weight_plus_offset(
  self : PhantomNode,
) -> @base.EdgeWeight {
  self.forward_weight_offset + self.forward_weight
}

///|
pub fn PhantomNode::get_reverse_weight_plus_offset(
  self : PhantomNode,
) -> @base.EdgeWeight {
  self.reverse_weight_offset + self.reverse_weight
}

///|
pub fn PhantomNode::get_forward_duration(
  self : PhantomNode,
) -> @base.EdgeDuration {
  self.forward_duration + self.forward_duration_offset
}

///|
pub fn PhantomNode::get_reverse_duration(
  self : PhantomNode,
) -> @base.EdgeDuration {
  self.reverse_duration + self.reverse_duration_offset
}

///|
pub fn PhantomNode::get_forward_distance(
  self : PhantomNode,
) -> @base.EdgeDistance {
  self.forward_distance + self.forward_distance_offset
}

///|
pub fn PhantomNode::get_reverse_distance(
  self : PhantomNode,
) -> @base.EdgeDistance {
  self.reverse_distance + self.reverse_distance_offset
}

///|
pub fn PhantomNode::get_forward_weight_as_source(
  self : PhantomNode,
) -> @base.EdgeWeight {
  self.approach_weight - self.get_forward_weight_plus_offset()
}

///|
pub fn PhantomNode::get_forward_weight_as_target(
  self : PhantomNode,
) -> @base.EdgeWeight {
  self.approach_weight + self.get_forward_weight_plus_offset()
}

///|
pub fn PhantomNode::get_reverse_weight_as_source(
  self : PhantomNode,
) -> @base.EdgeWeight {
  self.approach_weight - self.get_reverse_weight_plus_offset()
}

///|
pub fn PhantomNode::get_reverse_weight_as_target(
  self : PhantomNode,
) -> @base.EdgeWeight {
  self.approach_weight + self.get_reverse_weight_plus_offset()
}

///|
pub fn PhantomNode::get_forward_duration_as_source(
  self : PhantomNode,
) -> @base.EdgeDuration {
  self.approach_duration - self.get_forward_duration()
}

///|
pub fn PhantomNode::get_forward_duration_as_target(
  self : PhantomNode,
) -> @base.EdgeDuration {
  self.approach_duration + self.get_forward_duration()
}

///|
pub fn PhantomNode::get_reverse_duration_as_source(
  self : PhantomNode,
) -> @base.EdgeDuration {
  self.approach_duration - self.get_reverse_duration()
}

///|
pub fn PhantomNode::get_reverse_duration_as_target(
  self : PhantomNode,
) -> @base.EdgeDuration {
  self.approach_duration + self.get_reverse_duration()
}

///|
pub fn PhantomNode::get_forward_distance_as_source(
  self : PhantomNode,
) -> @base.EdgeDistance {
  self.approach_distance - self.get_forward_distance()
}

///|
pub fn PhantomNode::get_forward_distance_as_target(
  self : PhantomNode,
) -> @base.EdgeDistance {
  self.approach_distance + self.get_forward_distance()
}

///|
pub fn PhantomNode::get_reverse_distance_as_source(
  self : PhantomNode,
) -> @base.EdgeDistance {
  self.approach_distance - self.get_reverse_distance()
}

///|
pub fn PhantomNode::get_reverse_distance_as_target(
  self : PhantomNode,
) -> @base.EdgeDistance {
  self.approach_distance + self.get_reverse_distance()
}

///|
pub fn PhantomNode::is_bidirected(self : PhantomNode) -> Bool {
  self.forward_segment_id.enabled && self.reverse_segment_id.enabled
}

///|
pub fn PhantomNode::is_valid(self : PhantomNode) -> Bool {
  self.location.is_valid()
}

///|
pub fn PhantomNode::is_valid_with_node_count(
  self : PhantomNode,
  number_of_nodes : UInt32,
) -> Bool {
  self.location.is_valid() &&
  (
    self.forward_segment_id.id < number_of_nodes ||
    self.reverse_segment_id.id < number_of_nodes
  ) &&
  (
    self.forward_weight != @base.invalid_edge_weight ||
    self.reverse_weight != @base.invalid_edge_weight
  ) &&
  (
    self.forward_duration != @base.maximal_edge_duration ||
    self.reverse_duration != @base.maximal_edge_duration
  ) &&
  (
    self.forward_distance != @base.invalid_edge_distance ||
    self.reverse_distance != @base.invalid_edge_distance
  ) &&
  self.component.id != @base.INVALID_COMPONENTID
}

///|
pub fn PhantomNode::is_valid_for_coordinate(
  self : PhantomNode,
  number_of_nodes : UInt32,
  queried_coordinate : @geo.Coordinate,
) -> Bool {
  queried_coordinate == self.input_location &&
  self.is_valid_with_node_count(number_of_nodes)
}

///|
pub fn PhantomNode::is_valid_forward_source(self : PhantomNode) -> Bool {
  self.forward_segment_id.enabled && self.is_valid_forward_source
}

///|
pub fn PhantomNode::is_valid_forward_target(self : PhantomNode) -> Bool {
  self.forward_segment_id.enabled && self.is_valid_forward_target
}

///|
pub fn PhantomNode::is_valid_reverse_source(self : PhantomNode) -> Bool {
  self.reverse_segment_id.enabled && self.is_valid_reverse_source
}

///|
pub fn PhantomNode::is_valid_reverse_target(self : PhantomNode) -> Bool {
  self.reverse_segment_id.enabled && self.is_valid_reverse_target
}

///|
pub fn PhantomNode::get_bearing(
  self : PhantomNode,
  traversed_in_reverse : Bool,
) -> Int32 {
  let value = if traversed_in_reverse {
    @geo.reverse(self.bearing.to_double())
  } else {
    self.bearing.to_double()
  }
  if value < 0.0 {
    (value - 0.5).to_int()
  } else {
    (value + 0.5).to_int()
  }
}

///|
pub type PhantomNodeCandidates = Array[PhantomNode]

///|
pub type PhantomCandidateAlternatives = (
  PhantomNodeCandidates,
  PhantomNodeCandidates,
)

///|
pub(all) struct PhantomNodeWithDistance {
  phantom_node : PhantomNode
  distance : Double
}

///|
pub(all) struct PhantomEndpointCandidates {
  source_phantoms : PhantomNodeCandidates
  target_phantoms : PhantomNodeCandidates
}

///|
pub(all) struct PhantomCandidatesToTarget {
  source_phantoms : PhantomNodeCandidates
  target_phantom : PhantomNode
}

///|
pub fn candidatesSnappedLocation(
  candidates : ArrayView[PhantomNode],
) -> @geo.Coordinate {
  candidates[0].location
}

///|
pub fn candidatesInputLocation(
  candidates : ArrayView[PhantomNode],
) -> @geo.Coordinate {
  candidates[0].input_location
}

///|
pub fn candidatesHaveComponent(
  candidates : ArrayView[PhantomNode],
  component_id : UInt32,
) -> Bool {
  candidates.any(fn(candidate) { candidate.component.id == component_id })
}

///|
pub(all) struct PhantomEndpoints {
  source_phantom : PhantomNode
  target_phantom : PhantomNode
}
