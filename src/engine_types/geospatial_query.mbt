// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/geospatial_query.hpp

///|
pub(open) trait GeospatialEdgeData {
  fn u(Self) -> @base.NodeID
  fn v(Self) -> @base.NodeID
  fn forward_segment_id(Self) -> @base.SegmentID
  fn reverse_segment_id(Self) -> @base.SegmentID
  fn fwd_segment_position(Self) -> UInt16
  fn is_startpoint(Self) -> Bool
}

///|
pub(open) trait GeospatialCandidateSegment {
  fn data(Self) -> &GeospatialEdgeData
  fn fixed_projected_coordinate(Self) -> @geo.FloatCoordinate
}

///|
pub(open) trait GeospatialRTree {
  fn search_in_box(Self, bbox : @geo.RectangleInt2D) -> Array[
    &GeospatialEdgeData,
  ]
  fn search_in_range(
    Self,
    input_coordinate : @geo.Coordinate,
    max_distance : Double,
    filter : (&GeospatialCandidateSegment) -> (Bool, Bool),
  ) -> Array[&GeospatialCandidateSegment]
  fn nearest(
    Self,
    input_coordinate : @geo.Coordinate,
    filter : (&GeospatialCandidateSegment) -> (Bool, Bool),
    terminate : (Int32, &GeospatialCandidateSegment) -> Bool,
  ) -> Array[&GeospatialCandidateSegment]
  fn nearest_visit(
    Self,
    input_coordinate : @geo.Coordinate,
    filter : (&GeospatialCandidateSegment) -> (Bool, Bool),
    terminate : (Int32, &GeospatialCandidateSegment) -> Bool,
    visit : (&GeospatialCandidateSegment) -> Unit,
  ) -> Unit
}

///|
pub(open) trait GeospatialDataFacade {
  fn get_geometry_index(Self, edge_based_node_id : @base.NodeID) -> @base.GeometryID
  fn get_component_id(Self, edge_based_node_id : @base.NodeID) -> @base.ComponentID
  fn get_uncompressed_forward_geometry(Self, id : @base.PackedGeometryID) -> ArrayView[
    @base.NodeID,
  ]
  fn get_uncompressed_forward_weights(Self, id : @base.PackedGeometryID) -> ArrayView[
    @base.SegmentWeight,
  ]
  fn get_uncompressed_reverse_weights(Self, id : @base.PackedGeometryID) -> ArrayView[
    @base.SegmentWeight,
  ]
  fn get_uncompressed_forward_durations(Self, id : @base.PackedGeometryID) -> ArrayView[
    @base.SegmentDuration,
  ]
  fn get_uncompressed_reverse_durations(Self, id : @base.PackedGeometryID) -> ArrayView[
    @base.SegmentDuration,
  ]
  fn get_coordinate_of_node(Self, node_id : @base.NodeID) -> @geo.Coordinate
  fn exclude_node(Self, edge_based_node_id : @base.NodeID) -> Bool
  fn is_left_hand_driving(Self, edge_based_node_id : @base.NodeID) -> Bool
}

///|
pub struct GeospatialQuery[RTree, DataFacade] {
  rtree : RTree
  coordinates : ArrayView[@geo.Coordinate]
  datafacade : DataFacade
}

///|
pub fn[RTree, DataFacade] GeospatialQuery::new(
  rtree : RTree,
  coordinates : ArrayView[@geo.Coordinate],
  datafacade : DataFacade,
) -> GeospatialQuery[RTree, DataFacade] {
  { rtree, coordinates, datafacade, }
}

///|
pub fn[RTree : GeospatialRTree, DataFacade] GeospatialQuery::search(
  self : GeospatialQuery[RTree, DataFacade],
  bbox : @geo.RectangleInt2D,
) -> Array[&GeospatialEdgeData] {
  self.rtree.search_in_box(bbox)
}

///|
pub fn[RTree : GeospatialRTree, DataFacade : GeospatialDataFacade] GeospatialQuery::nearest_phantom_nodes_within_distance(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  approach : @geo.Approach,
  max_distance : Double,
  bearing_with_range : @geo.Bearing?,
  use_all_edges : Bool?,
) -> Array[PhantomNodeWithDistance] {
  let results = self.rtree.search_in_range(input_coordinate, max_distance, fn(
    segment,
  ) {
    if check_segment_distance(input_coordinate, segment, max_distance) {
      (false, false)
    } else {
      geospatial_pair_and(
        self.check_segment_exclude(segment),
        self.check_approach(input_coordinate, segment, approach),
        self.has_valid_edge(segment, use_all_edges.unwrap_or(false)),
        self.check_segment_bearing_optional(segment, bearing_with_range),
      )
    }
  })
  self.make_phantom_nodes(input_coordinate, results)
}

///|
pub fn[RTree : GeospatialRTree, DataFacade : GeospatialDataFacade] GeospatialQuery::nearest_phantom_nodes(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  approach : @geo.Approach,
  max_results : Int32,
  max_distance : Double?,
  bearing_with_range : @geo.Bearing?,
  use_all_edges : Bool?,
) -> Array[PhantomNodeWithDistance] {
  let results : Array[PhantomNodeWithDistance] = []
  self.rtree.nearest_visit(
    input_coordinate,
    fn(segment) {
      geospatial_pair_and(
        self.check_segment_exclude(segment),
        self.check_approach(input_coordinate, segment, approach),
        self.has_valid_edge(segment, use_all_edges.unwrap_or(false)),
        self.check_segment_bearing_optional(segment, bearing_with_range),
      )
    },
    fn(num_results, segment) {
      if num_results >= max_results {
        true
      } else {
        match max_distance {
          Some(distance) =>
            distance != -1.0 &&
            check_segment_distance(input_coordinate, segment, distance)
          None => false
        }
      }
    },
    segment => {
      results.push(self.make_phantom_node(input_coordinate, segment.data()))
    },
  )
  results
}

///|
pub fn[RTree : GeospatialRTree, DataFacade : GeospatialDataFacade] GeospatialQuery::nearest_candidates_with_alternative_from_big_component(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  approach : @geo.Approach,
  max_distance : Double?,
  bearing_with_range : @geo.Bearing?,
  use_all_edges : Bool?,
) -> PhantomCandidateAlternatives {
  let mut has_nearest = false
  let mut has_big_component = false
  let mut nearest_coord = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let mut big_component_coord = nearest_coord
  let mut big_component_distance = @double.max_value
  let results = self.rtree.nearest(
    input_coordinate,
    fn(segment) {
      let data = segment.data()
      let is_big_component = !self.datafacade.get_component_id(
          GeospatialEdgeData::forward_segment_id(data).id,
        ).is_tiny
      let coordinate = fixed_candidate_coordinate(segment)
      let not_nearest = has_nearest && coordinate != nearest_coord
      let not_big_component = has_big_component &&
        coordinate != big_component_coord
      if (!is_big_component && not_nearest) ||
        (is_big_component && not_big_component) {
        (false, false)
      } else {
        let valid = geospatial_pair_and(
          self.check_segment_exclude(segment),
          self.check_approach(input_coordinate, segment, approach),
          self.has_valid_edge(segment, use_all_edges.unwrap_or(false)),
          self.check_segment_bearing_optional(segment, bearing_with_range),
        )
        if valid.0 || valid.1 {
          if !has_nearest {
            has_nearest = true
            nearest_coord = coordinate
          }
          if is_big_component && !has_big_component {
            has_big_component = true
            big_component_coord = coordinate
            big_component_distance = segment_distance(input_coordinate, segment)
          }
        }
        valid
      }
    },
    fn(_num_results, segment) {
      let distance = segment_distance(input_coordinate, segment)
      let further_than_big_component = distance > big_component_distance
      let no_more_candidates = has_big_component && further_than_big_component
      let too_far_away = match max_distance {
        Some(maximum) => maximum != -1.0 && distance > maximum
        None => false
      }
      no_more_candidates || too_far_away
    },
  )
  self.make_alternative_big_candidates(input_coordinate, nearest_coord, results)
}

///|
fn[RTree, DataFacade : GeospatialDataFacade] GeospatialQuery::make_phantom_nodes(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  candidates : ArrayView[&GeospatialCandidateSegment],
) -> Array[PhantomNodeWithDistance] {
  let result : Array[PhantomNodeWithDistance] = []
  for candidate in candidates {
    result.push(self.make_phantom_node(input_coordinate, candidate.data()))
  }
  result
}

///|
fn check_segment_distance(
  input_coordinate : @geo.Coordinate,
  segment : &GeospatialCandidateSegment,
  max_distance : Double,
) -> Bool {
  segment_distance(input_coordinate, segment) > max_distance
}

///|
fn segment_distance(
  input_coordinate : @geo.Coordinate,
  segment : &GeospatialCandidateSegment,
) -> Double {
  let projected = fixed_candidate_coordinate(segment)
  let wgs84 = @geo.to_wgs84(@geo.FloatCoordinate::from_coordinate(projected))
  @geo.great_circle_distance(
    input_coordinate,
    @geo.Coordinate::from_float_coordinate(wgs84),
  )
}

///|
fn fixed_candidate_coordinate(
  segment : &GeospatialCandidateSegment,
) -> @geo.Coordinate {
  @geo.Coordinate::from_float_coordinate(segment.fixed_projected_coordinate())
}

///|
fn[RTree, DataFacade : GeospatialDataFacade] GeospatialQuery::make_alternative_big_candidates(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  nearest_coord : @geo.Coordinate,
  results : ArrayView[&GeospatialCandidateSegment],
) -> PhantomCandidateAlternatives {
  let nearest_phantoms : PhantomNodeCandidates = []
  let big_component_phantoms : PhantomNodeCandidates = []
  for segment in results {
    let fixed_coordinate = fixed_candidate_coordinate(segment)
    let candidates = if fixed_coordinate == nearest_coord {
      nearest_phantoms
    } else {
      big_component_phantoms
    }
    self.add_candidate(input_coordinate, candidates, segment.data())
  }
  (nearest_phantoms, big_component_phantoms)
}

///|
fn[RTree, DataFacade : GeospatialDataFacade] GeospatialQuery::add_candidate(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  candidates : PhantomNodeCandidates,
  data : &GeospatialEdgeData,
) -> Unit {
  let forward_id = GeospatialEdgeData::forward_segment_id(data)
  let reverse_id = GeospatialEdgeData::reverse_segment_id(data)
  let mut index = -1
  for i, candidate in candidates {
    if candidate.forward_segment_id.id == forward_id.id &&
      candidate.reverse_segment_id.id == reverse_id.id {
      index = i
      break
    }
  }
  let node = self.make_phantom_node(input_coordinate, data).phantom_node
  if index == -1 {
    candidates.push(node)
  } else {
    let previous = candidates[index]
    let previous_has_both_directions = previous.forward_segment_id.enabled &&
      previous.reverse_segment_id.enabled
    let current_has_both_directions = forward_id.enabled && reverse_id.enabled
    let replace = if previous.fwd_segment_position <
      GeospatialEdgeData::fwd_segment_position(data) {
      current_has_both_directions && !previous_has_both_directions
    } else {
      !previous.forward_segment_id.enabled ||
      !previous.reverse_segment_id.enabled ||
      current_has_both_directions
    }
    if replace {
      candidates[index] = node
    }
  }
}

///|
fn geospatial_pair_and(
  first : (Bool, Bool),
  second : (Bool, Bool),
  third : (Bool, Bool),
  fourth : (Bool, Bool),
) -> (Bool, Bool) {
  (
    first.0 && second.0 && third.0 && fourth.0,
    first.1 && second.1 && third.1 && fourth.1,
  )
}

///|
fn[RTree, DataFacade : GeospatialDataFacade] GeospatialQuery::check_segment_exclude(
  self : GeospatialQuery[RTree, DataFacade],
  segment : &GeospatialCandidateSegment,
) -> (Bool, Bool) {
  let data = segment.data()
  let forward = GeospatialEdgeData::forward_segment_id(data)
  let reverse = GeospatialEdgeData::reverse_segment_id(data)
  (
    !forward.enabled || !self.datafacade.exclude_node(forward.id),
    !reverse.enabled || !self.datafacade.exclude_node(reverse.id),
  )
}

///|
fn[RTree, DataFacade : GeospatialDataFacade] GeospatialQuery::check_approach(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  segment : &GeospatialCandidateSegment,
  approach : @geo.Approach,
) -> (Bool, Bool) {
  let data = segment.data()
  let forward = GeospatialEdgeData::forward_segment_id(data)
  let reverse = GeospatialEdgeData::reverse_segment_id(data)
  let is_oneway = !(forward.enabled && reverse.enabled)
  if !is_oneway && (approach == @geo.CURB || approach == @geo.OPPOSITE) {
    let source = self.coordinates[GeospatialEdgeData::u(data).reinterpret_as_int()]
    let target = self.coordinates[GeospatialEdgeData::v(data).reinterpret_as_int()]
    let mut input_is_at_right = !@geo.is_ccw(source, target, input_coordinate)
    if self.datafacade.is_left_hand_driving(forward.id) {
      input_is_at_right = !input_is_at_right
    }
    if approach == @geo.OPPOSITE {
      input_is_at_right = !input_is_at_right
    }
    (input_is_at_right, !input_is_at_right)
  } else {
    (true, true)
  }
}

///|
fn[RTree, DataFacade] GeospatialQuery::check_segment_bearing_optional(
  self : GeospatialQuery[RTree, DataFacade],
  segment : &GeospatialCandidateSegment,
  filter_bearing : @geo.Bearing?,
) -> (Bool, Bool) {
  match filter_bearing {
    Some(bearing) => self.check_segment_bearing(segment, bearing)
    None => (true, true)
  }
}

///|
fn[RTree, DataFacade] GeospatialQuery::check_segment_bearing(
  self : GeospatialQuery[RTree, DataFacade],
  segment : &GeospatialCandidateSegment,
  filter_bearing : @geo.Bearing,
) -> (Bool, Bool) {
  let data = segment.data()
  let forward_id = GeospatialEdgeData::forward_segment_id(data)
  let reverse_id = GeospatialEdgeData::reverse_segment_id(data)
  let forward_bearing = @geo.bearing(
    self.coordinates[GeospatialEdgeData::u(data).reinterpret_as_int()],
    self.coordinates[GeospatialEdgeData::v(data).reinterpret_as_int()],
  )
  let backward_bearing = if forward_bearing + 180.0 > 360.0 {
    forward_bearing - 180.0
  } else {
    forward_bearing + 180.0
  }
  let forward_valid = @geo.check_in_bounds(
      @math.floor(forward_bearing + 0.5).to_int(),
      filter_bearing.bearing.to_int(),
      filter_bearing.range.to_int(),
    ) &&
    forward_id.enabled
  let reverse_valid = @geo.check_in_bounds(
      @math.floor(backward_bearing + 0.5).to_int(),
      filter_bearing.bearing.to_int(),
      filter_bearing.range.to_int(),
    ) &&
    reverse_id.enabled
  (forward_valid, reverse_valid)
}

///|
fn[RTree, DataFacade : GeospatialDataFacade] GeospatialQuery::has_valid_edge(
  self : GeospatialQuery[RTree, DataFacade],
  segment : &GeospatialCandidateSegment,
  use_all_edges : Bool,
) -> (Bool, Bool) {
  let data = segment.data()
  let forward_id = GeospatialEdgeData::forward_segment_id(data)
  let geometry_id = self.datafacade.get_geometry_index(forward_id.id).id
  let position = GeospatialEdgeData::fwd_segment_position(data).to_int()
  let forward_weights = self.datafacade.get_uncompressed_forward_weights(
    geometry_id,
  )
  let reverse_weights = self.datafacade.get_uncompressed_reverse_weights(
    geometry_id,
  )
  let forward_valid = forward_weights[position] != @base.invalid_segment_weight
  let reverse_index = reverse_weights.length() - position - 1
  let reverse_valid = reverse_weights[reverse_index] !=
    @base.invalid_segment_weight
  let use_segment = GeospatialEdgeData::is_startpoint(data) || use_all_edges
  (
    forward_id.enabled && forward_valid && use_segment,
    GeospatialEdgeData::reverse_segment_id(data).enabled &&
    reverse_valid &&
    use_segment,
  )
}

///|
fn[RTree, DataFacade : GeospatialDataFacade] GeospatialQuery::make_phantom_node(
  self : GeospatialQuery[RTree, DataFacade],
  input_coordinate : @geo.Coordinate,
  data : &GeospatialEdgeData,
) -> PhantomNodeWithDistance {
  let u = GeospatialEdgeData::u(data)
  let v = GeospatialEdgeData::v(data)
  // Reproject in floating point for the WGS84 location and the cost ratio.
  let (distance, point_on_segment, raw_ratio) = @geo.perpendicular_distance_with_nearest(
    self.coordinates[u.reinterpret_as_int()],
    self.coordinates[v.reinterpret_as_int()],
    input_coordinate,
  )
  let forward_id = GeospatialEdgeData::forward_segment_id(data)
  let reverse_id = GeospatialEdgeData::reverse_segment_id(data)
  let geometry_id = self.datafacade.get_geometry_index(forward_id.id).id
  let component = self.datafacade.get_component_id(forward_id.id)
  let forward_weights = self.datafacade.get_uncompressed_forward_weights(
    geometry_id,
  )
  let reverse_weights = self.datafacade.get_uncompressed_reverse_weights(
    geometry_id,
  )
  let forward_durations = self.datafacade.get_uncompressed_forward_durations(
    geometry_id,
  )
  let reverse_durations = self.datafacade.get_uncompressed_reverse_durations(
    geometry_id,
  )
  let forward_geometry = self.datafacade.get_uncompressed_forward_geometry(
    geometry_id,
  )
  let position = GeospatialEdgeData::fwd_segment_position(data).to_int()
  let mut forward_weight_offset_raw = 0U
  let mut forward_duration_offset_raw = 0U
  for i in 0..<position {
    forward_weight_offset_raw += forward_weights[i].value()
    forward_duration_offset_raw += forward_durations[i].value()
  }
  let mut forward_distance_offset : @base.EdgeDistance = @base.to_alias(0.0F)
  for i in 0..<position {
    forward_distance_offset = forward_distance_offset +
      @base.to_alias(
        Float::from_double(
          @geo.great_circle_distance(
            self.datafacade.get_coordinate_of_node(forward_geometry[i]),
            self.datafacade.get_coordinate_of_node(forward_geometry[i + 1]),
          ),
        ),
      )
  }
  let reverse_weight_offset_end = reverse_weights.length() - position - 1
  let mut reverse_weight_offset_raw = 0U
  let mut reverse_duration_offset_raw = 0U
  for i in 0..<reverse_weight_offset_end {
    reverse_weight_offset_raw += reverse_weights[i].value()
    reverse_duration_offset_raw += reverse_durations[i].value()
  }
  let mut reverse_distance_offset : @base.EdgeDistance = @base.to_alias(0.0F)
  let reverse_distance_start = position + 1
  let reverse_distance_end = forward_geometry.length() - 1
  for i in reverse_distance_start..<reverse_distance_end {
    reverse_distance_offset = reverse_distance_offset +
      @base.to_alias(
        Float::from_double(
          @geo.great_circle_distance(
            self.datafacade.get_coordinate_of_node(forward_geometry[i]),
            self.datafacade.get_coordinate_of_node(forward_geometry[i + 1]),
          ),
        ),
      )
  }
  let reverse_weight_index = reverse_weights.length() - position - 1
  let reverse_duration_index = reverse_durations.length() - position - 1
  let mut ratio = raw_ratio
  ratio = if ratio < 0.0 { 0.0 } else if ratio > 1.0 { 1.0 } else { ratio }
  let forward_weight : @base.EdgeWeight = @base.to_alias(
    forward_weights[position].value().reinterpret_as_int(),
  )
  let reverse_weight : @base.EdgeWeight = @base.to_alias(
    reverse_weights[reverse_weight_index].value().reinterpret_as_int(),
  )
  let forward_duration : @base.EdgeDuration = @base.to_alias(
    forward_durations[position].value().reinterpret_as_int(),
  )
  let reverse_duration : @base.EdgeDuration = @base.to_alias(
    reverse_durations[reverse_duration_index].value().reinterpret_as_int(),
  )
  let mut forward_weight = forward_weight
  let mut reverse_weight = reverse_weight
  let mut forward_duration = forward_duration
  let mut reverse_duration = reverse_duration
  if forward_id.id != @base.SPECIAL_SEGMENTID {
    forward_weight = @base.to_alias(
      (forward_weight.value().to_double() * ratio).to_int(),
    )
    forward_duration = @base.to_alias(
      (forward_duration.value().to_double() * ratio).to_int(),
    )
  }
  if reverse_id.id != @base.SPECIAL_SEGMENTID {
    reverse_weight = reverse_weight -
      @base.to_alias((reverse_weight.value().to_double() * ratio).to_int())
    reverse_duration = reverse_duration -
      @base.to_alias((reverse_duration.value().to_double() * ratio).to_int())
  }
  let forward_distance = @base.to_alias(
    Float::from_double(
      @geo.great_circle_distance(
        self.datafacade.get_coordinate_of_node(forward_geometry[position]),
        point_on_segment,
      ),
    ),
  )
  let reverse_distance = @base.to_alias(
    Float::from_double(
      @geo.great_circle_distance(
        point_on_segment,
        self.datafacade.get_coordinate_of_node(forward_geometry[position + 1]),
      ),
    ),
  )
  let forward_weight_offset : @base.EdgeWeight = @base.to_alias(
    forward_weight_offset_raw.reinterpret_as_int(),
  )
  let reverse_weight_offset : @base.EdgeWeight = @base.to_alias(
    reverse_weight_offset_raw.reinterpret_as_int(),
  )
  let forward_duration_offset : @base.EdgeDuration = @base.to_alias(
    forward_duration_offset_raw.reinterpret_as_int(),
  )
  let reverse_duration_offset : @base.EdgeDuration = @base.to_alias(
    reverse_duration_offset_raw.reinterpret_as_int(),
  )
  let is_forward_valid_source = !has_invalid_segment_weight(
    forward_weights,
    0,
    forward_weights.length(),
  )
  let is_forward_valid_target = !has_invalid_segment_weight(
    forward_weights,
    0,
    position + 1,
  )
  let is_reverse_valid_source = !has_invalid_segment_weight(
    reverse_weights,
    0,
    reverse_weights.length(),
  )
  let is_reverse_valid_target = !has_invalid_segment_weight(
    reverse_weights,
    0,
    reverse_weights.length() - position,
  )
  let bearing_value = @geo.bearing(
    self.coordinates[u.reinterpret_as_int()],
    self.coordinates[v.reinterpret_as_int()],
  )
  let phantom = PhantomNode::from_segment_data(
    forward_id,
    reverse_id,
    component,
    forward_weight,
    reverse_weight,
    forward_weight_offset,
    reverse_weight_offset,
    forward_distance,
    reverse_distance,
    forward_distance_offset,
    reverse_distance_offset,
    forward_duration,
    reverse_duration,
    forward_duration_offset,
    reverse_duration_offset,
    is_forward_valid_source,
    is_forward_valid_target,
    is_reverse_valid_source,
    is_reverse_valid_target,
    point_on_segment,
    input_coordinate,
    GeospatialEdgeData::fwd_segment_position(data),
    bearing_value.to_int().to_uint16(),
  )
  PhantomNodeWithDistance::{ phantom_node: phantom, distance, }
}

///|
fn has_invalid_segment_weight(
  weights : ArrayView[@base.SegmentWeight],
  first : Int32,
  last : Int32,
) -> Bool {
  for i in first..<last {
    if weights[i] == @base.invalid_segment_weight {
      return true
    }
  }
  false
}
