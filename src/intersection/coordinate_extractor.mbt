// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection/coordinate_extractor.hpp, src/extractor/intersection/coordinate_extractor.cpp

///|
const DESIRED_COORDINATE_DIFFERENCE : Double = 2.0

///|
const LOOKAHEAD_DISTANCE_WITHOUT_LANES : Double = 10.0

///|
const FAR_LOOKAHEAD_DISTANCE : Double = 40.0

///|
const ASSUMED_LANE_COUNT : Byte = 2

///|
priv enum CoordinateSource {
  LiveArray(Array[@geo.Coordinate])
  FixedView(ArrayView[@geo.Coordinate])
}

///|
fn CoordinateSource::view(
  self : CoordinateSource,
) -> ArrayView[@geo.Coordinate] {
  match self {
    LiveArray(coordinates) => coordinates[:]
    FixedView(coordinates) => coordinates
  }
}

///|
pub struct CoordinateExtractor {
  priv node_based_graph : @model.NodeBasedDynamicGraph
  priv compressed_geometries : @model.CompressedEdgeContainer
  priv node_coordinates : CoordinateSource
}

///|
pub fn CoordinateExtractor::new(
  node_based_graph : @model.NodeBasedDynamicGraph,
  compressed_geometries : @model.CompressedEdgeContainer,
  node_coordinates : Array[@geo.Coordinate],
) -> CoordinateExtractor {
  {
    node_based_graph,
    compressed_geometries,
    node_coordinates: LiveArray(node_coordinates),
  }
}

///|
fn CoordinateExtractor::new_from_view(
  node_based_graph : @model.NodeBasedDynamicGraph,
  compressed_geometries : @model.CompressedEdgeContainer,
  node_coordinates : ArrayView[@geo.Coordinate],
) -> CoordinateExtractor {
  {
    node_based_graph,
    compressed_geometries,
    node_coordinates: FixedView(node_coordinates),
  }
}

///|
/// Find the coordinate that best represents the road's direction at the turn.
pub fn CoordinateExtractor::get_coordinate_along_road(
  self : CoordinateExtractor,
  intersection_node : @base.NodeID,
  turn_edge : @base.EdgeID,
  traversed_in_reverse : Bool,
  to_node : @base.NodeID,
  intersection_lanes : Byte,
) -> @geo.Coordinate raise @base.Exception {
  let coordinates = self.get_coordinates_along_road(
    intersection_node, turn_edge, traversed_in_reverse, to_node,
  )
  self.extract_representative_coordinate(
    intersection_node,
    turn_edge,
    traversed_in_reverse,
    to_node,
    intersection_lanes,
    coordinates[:],
  )
}

///|
/// Return the road geometry in travel order, removing consecutive duplicates
/// from compressed geometries.
pub fn CoordinateExtractor::get_coordinates_along_road(
  self : CoordinateExtractor,
  intersection_node : @base.NodeID,
  turn_edge : @base.EdgeID,
  traversed_in_reverse : Bool,
  to_node : @base.NodeID,
) -> Array[@geo.Coordinate] raise @base.Exception {
  let node_coordinates = self.node_coordinates.view()
  let intersection = node_coordinates[intersection_node.reinterpret_as_int()]
  if !self.compressed_geometries.has_entry_for_id(turn_edge) {
    let target = node_coordinates[to_node.reinterpret_as_int()]
    return if traversed_in_reverse {
      [target, intersection]
    } else {
      [intersection, target]
    }
  }
  let geometry = self.compressed_geometries.get_bucket_reference(turn_edge)
  let coordinates : Array[@geo.Coordinate] = Array(
    capacity=geometry.length() + 2,
  )
  if traversed_in_reverse {
    for i in 0..<geometry.length() {
      let edge = geometry[geometry.length() - 1 - i]
      coordinates.push(node_coordinates[edge.node_id.reinterpret_as_int()])
    }
    coordinates.push(intersection)
  } else {
    coordinates.push(intersection)
    for edge in geometry {
      coordinates.push(node_coordinates[edge.node_id.reinterpret_as_int()])
    }
  }
  let mut unique_count = 1
  for i in 1..<coordinates.length() {
    let coordinate = coordinates[i]
    if coordinates[unique_count - 1] != coordinate {
      coordinates[unique_count] = coordinate
      unique_count += 1
    }
  }
  coordinates.truncate(unique_count)
  coordinates
}

///|
pub fn CoordinateExtractor::get_forward_coordinates_along_road(
  self : CoordinateExtractor,
  from : @base.NodeID,
  turn_edge : @base.EdgeID,
) -> Array[@geo.Coordinate] raise @base.Exception {
  self.get_coordinates_along_road(
    from,
    turn_edge,
    false,
    @model.get_target(self.node_based_graph, turn_edge),
  )
}

///|
/// Find the first geometry point more than one metre from the turn.
pub fn CoordinateExtractor::get_coordinate_close_to_turn(
  self : CoordinateExtractor,
  from_node : @base.NodeID,
  turn_edge : @base.EdgeID,
  traversed_in_reverse : Bool,
  to_node : @base.NodeID,
) -> @geo.Coordinate raise @base.Exception {
  let (start_node, end_node) = if traversed_in_reverse {
    (to_node, from_node)
  } else {
    (from_node, to_node)
  }
  let node_coordinates = self.node_coordinates.view()
  if self.compressed_geometries.has_entry_for_id(turn_edge) {
    let geometry = self.compressed_geometries.get_bucket_reference(turn_edge)
    let start = node_coordinates[start_node.reinterpret_as_int()]
    for i in 0..<geometry.length() {
      let index = if traversed_in_reverse {
        geometry.length() - 1 - i
      } else {
        i
      }
      let coordinate = node_coordinates[geometry[index].node_id.reinterpret_as_int()]
      if @geo.great_circle_distance(coordinate, start) > 1.0 {
        return coordinate
      }
    }
  }
  node_coordinates[end_node.reinterpret_as_int()]
}

///|
/// Collect a zero sentinel followed by segment lengths through the segment
/// that first reaches the limit, or through the end of the road.
pub fn CoordinateExtractor::prepare_length_cache(
  _self : CoordinateExtractor,
  coordinates : ArrayView[@geo.Coordinate],
  limit : Double,
) -> FixedArray[Double] {
  // The coordinates are nonempty and the limit is nonnegative.
  let distances = FixedArray::make(coordinates.length(), 0.0)
  let mut accumulated = 0.0
  for i in 1..<coordinates.length() {
    let distance = @geo.great_circle_distance(
      coordinates[i - 1],
      coordinates[i],
    )
    accumulated += distance
    distances[i] = distance
    if accumulated >= limit {
      return if i + 1 == coordinates.length() {
        distances
      } else {
        FixedArray::makei(i + 1, index => distances[index])
      }
    }
  }
  distances
}

///|
fn interpolation_factor(
  desired_distance : Double,
  distance_to_first : Double,
  distance_to_second : Double,
) -> Double {
  // The desired distance is between the segment endpoints.
  let segment_length = distance_to_second - distance_to_first
  let missing_distance = desired_distance - distance_to_first
  let factor = missing_distance / segment_length
  if factor > 1.0 {
    1.0
  } else if factor > 0.0 {
    factor
  } else {
    0.0
  }
}

///|
fn extract_at_length(
  distance : Double,
  coordinates : ArrayView[@geo.Coordinate],
  segment_length : (Int32) -> Double,
) -> @geo.Coordinate {
  // The coordinates are nonempty.
  let mut accumulated = 0.0
  for i in 1..<coordinates.length() {
    let length = segment_length(i)
    if accumulated + length >= distance {
      return @geo.interpolate_linear(
        interpolation_factor(distance - accumulated, 0.0, length),
        coordinates[i - 1],
        coordinates[i],
      )
    }
    accumulated += length
  }
  coordinates[coordinates.length() - 1]
}

///|
pub fn CoordinateExtractor::extract_coordinate_at_length(
  _self : CoordinateExtractor,
  distance : Double,
  coordinates : ArrayView[@geo.Coordinate],
) -> @geo.Coordinate {
  extract_at_length(distance, coordinates, i => {
    @geo.great_circle_distance(coordinates[i - 1], coordinates[i])
  })
}

///|
/// Use a complete cache of per-segment lengths to interpolate along the road.
pub fn CoordinateExtractor::extract_coordinate_at_length_with_cache(
  _self : CoordinateExtractor,
  distance : Double,
  coordinates : ArrayView[@geo.Coordinate],
  length_cache : FixedArray[Double],
) -> @geo.Coordinate {
  // The cache has one entry for each coordinate.
  extract_at_length(distance, coordinates, i => length_cache[i])
}

///|
/// Keep the prefix through the requested distance, interpolating its endpoint.
pub fn CoordinateExtractor::trim_coordinates_to_length(
  _self : CoordinateExtractor,
  coordinates : ArrayView[@geo.Coordinate],
  desired_length : Double,
  length_cache~ : FixedArray[Double] = [],
) -> Array[@geo.Coordinate] {
  // Trimming takes at least two coordinates and a nonnegative distance.
  let use_cache = length_cache.length() > 0
  if use_cache &&
    length_cache[length_cache.length() - 1] < desired_length &&
    coordinates.length() >= 2 {
    // The prepared cache already selected the final segment. Its last entry
    // gives the distance along that segment.
    let last = coordinates.length().min(length_cache.length()) - 1
    let result = coordinates[:last + 1].to_owned()
    let distance = @geo.great_circle_distance(result[last - 1], result[last])
    if distance > 0.0 {
      let factor = interpolation_factor(
        length_cache[length_cache.length() - 1],
        0.0,
        distance,
      )
      result[last] = @geo.interpolate_linear(
        factor,
        result[last - 1],
        result[last],
      )
    }
    return result
  }
  let mut distance_to_current = 0.0
  for i in 1..<coordinates.length() {
    let distance_to_next = if use_cache {
      length_cache[i]
    } else {
      distance_to_current +
      @geo.great_circle_distance(coordinates[i - 1], coordinates[i])
    }
    if distance_to_next >= desired_length {
      let result = coordinates[:i].to_owned()
      result.push(
        @geo.interpolate_linear(
          interpolation_factor(
            desired_length, distance_to_current, distance_to_next,
          ),
          coordinates[i - 1],
          coordinates[i],
        ),
      )
      return result
    }
    distance_to_current = distance_to_next
  }
  coordinates.to_owned()
}

///|
/// Drop the prefix of the requested length and interpolate the new first point.
pub fn CoordinateExtractor::trim_coordinates_by_length_front(
  _self : CoordinateExtractor,
  coordinates : ArrayView[@geo.Coordinate],
  desired_length : Double,
) -> Array[@geo.Coordinate] {
  // The requested length is nonnegative.
  let mut distance_to_index = 0.0
  for i in 1..<coordinates.length() {
    let next_distance = distance_to_index +
      @geo.great_circle_distance(coordinates[i - 1], coordinates[i])
    if next_distance >= desired_length {
      let result = coordinates[i - 1:].to_owned()
      let factor = interpolation_factor(
        desired_length, distance_to_index, next_distance,
      )
      result[0] = @geo.interpolate_linear(
        factor,
        coordinates[i - 1],
        coordinates[i],
      )
      return result
    }
    distance_to_index = next_distance
  }
  []
}

///|
/// Move the head toward the turn by 90 percent of the base's offset.
pub fn CoordinateExtractor::get_corrected_coordinate(
  _self : CoordinateExtractor,
  fixpoint : @geo.Coordinate,
  vector_base : @geo.Coordinate,
  vector_head : @geo.Coordinate,
) -> @geo.Coordinate {
  if @geo.great_circle_distance(vector_base, vector_head) <
    DESIRED_COORDINATE_DIFFERENCE {
    return vector_head
  }
  let lon_offset = 90 * (vector_base.lon.0 - fixpoint.lon.0) / 100
  let lat_offset = 90 * (vector_base.lat.0 - fixpoint.lat.0) / 100
  @geo.Coordinate::new(
    @geo.FixedLongitude(vector_head.lon.0 - lon_offset),
    @geo.FixedLatitude(vector_head.lat.0 - lat_offset),
  )
}

///|
/// Sample the road at a constant interval up to the maximum sample length.
pub fn CoordinateExtractor::sample_coordinates(
  _self : CoordinateExtractor,
  coordinates : ArrayView[@geo.Coordinate],
  max_sample_length : Double,
  rate : Double,
) -> Array[@geo.Coordinate] {
  // Sampling takes a positive rate and at least two coordinates.
  let sampled = Array(capacity=(max_sample_length / rate).ceil().to_int() + 2)
  sampled.push(coordinates[0])
  let mut carry_length = 0.0
  let mut total_length = 0.0
  for i in 1..<coordinates.length() {
    if total_length > max_sample_length {
      break
    }
    let previous = coordinates[i - 1]
    let current = coordinates[i]
    let distance = @geo.great_circle_distance(previous, current)
    if carry_length + distance >= rate {
      let base_sample = rate - carry_length
      let remaining_length = (max_sample_length - total_length).min(distance)
      let sample_count = ((remaining_length + carry_length) / rate)
        .floor()
        .to_int()
      for sample in 0..<sample_count {
        let factor = interpolation_factor(
          base_sample + sample.to_double() * rate,
          0.0,
          distance,
        )
        sampled.push(@geo.interpolate_linear(factor, previous, current))
      }
      carry_length = distance + carry_length - sample_count.to_double() * rate
    } else {
      carry_length += distance
    }
    total_length += distance
  }
  sampled
}

///|
fn offset_correction_factor(road : @model.RoadClassification) -> Double {
  if road.is_motorway_class() || road.is_ramp_class() {
    return 2.5
  }
  let priority = road.get_class()
  if priority == @model.TRUNK {
    2.0
  } else if priority == @model.PRIMARY {
    1.5
  } else {
    1.0
  }
}

///|
fn project_coordinate(
  source : @geo.Coordinate,
  target : @geo.Coordinate,
  point : @geo.Coordinate,
) -> @geo.Coordinate {
  let (_, projected) = @geo.project_point_on_segment(
    @geo.FloatCoordinate::from_coordinate(source),
    @geo.FloatCoordinate::from_coordinate(target),
    @geo.FloatCoordinate::from_coordinate(point),
  )
  @geo.Coordinate::from_float_coordinate(projected)
}

///|
fn deviation_from_segment(
  source : @geo.Coordinate,
  target : @geo.Coordinate,
  point : @geo.Coordinate,
) -> Double {
  @geo.great_circle_distance(project_coordinate(source, target, point), point)
}

///|
fn max_deviation(
  coordinates : ArrayView[@geo.Coordinate],
  source : @geo.Coordinate,
  target : @geo.Coordinate,
) -> Double {
  let mut maximum = 0.0
  for coordinate in coordinates {
    let deviation = deviation_from_segment(source, target, coordinate)
    if deviation > maximum {
      maximum = deviation
    }
  }
  maximum
}

///|
fn CoordinateExtractor::regression_line(
  self : CoordinateExtractor,
  coordinates : ArrayView[@geo.Coordinate],
) -> (@geo.Coordinate, @geo.Coordinate) {
  let sampled = self.sample_coordinates(
    coordinates,
    FAR_LOOKAHEAD_DISTANCE,
    1.0,
  )
  let front = coordinates[0]
  let back = coordinates[coordinates.length() - 1]
  if sampled.length() < 2 {
    return (front, back)
  }
  let (source, target) = @geo.least_square_regression(sampled[:])
  (
    project_coordinate(source, target, front),
    project_coordinate(source, target, back),
  )
}

///|
fn straight_prefix(
  coordinates : ArrayView[@geo.Coordinate],
  segment_distances : FixedArray[Double],
) -> (Int32, Double) {
  let mut straight_distance = segment_distances[1]
  for i in 2..<coordinates.length() {
    if max_deviation(coordinates[:i], coordinates[0], coordinates[i]) <
      0.25 * @model.ASSUMED_LANE_WIDTH {
      straight_distance += segment_distances[i]
    } else {
      return (i - 1, straight_distance)
    }
  }
  (coordinates.length() - 1, straight_distance)
}

///|
fn is_direct_offset(
  coordinates : ArrayView[@geo.Coordinate],
  straight_index : Int32,
  straight_distance : Double,
  segment_length : Double,
  segment_distances : FixedArray[Double],
  considered_lanes : Byte,
) -> Bool {
  let offset_index = straight_index.max(1)
  if offset_index + 1 >= coordinates.length() {
    return false
  }
  let mut offset_distance = 0.0
  for i in 0..<=offset_index {
    offset_distance += segment_distances[i]
  }
  let lane_offset = 0.5 *
    considered_lanes.to_int().to_double() *
    @model.ASSUMED_LANE_WIDTH
  if !(offset_distance - lane_offset < @model.ASSUMED_LANE_WIDTH) {
    return false
  }
  if segment_length < 0.4 * FAR_LOOKAHEAD_DISTANCE {
    return false
  }
  if segment_length - straight_distance.max(segment_distances[1]) <
    0.1 * segment_length {
    return false
  }
  // Compare through the first individual segment at least 30 metres long.
  let last = coordinates.length() - 1
  let mut comparison_end = last
  for i in offset_index..<segment_distances.length() {
    if segment_distances[i] >= 30.0 {
      comparison_end = i.min(last)
      break
    }
  }
  0.5 * @model.ASSUMED_LANE_WIDTH >
  max_deviation(
    coordinates[offset_index:comparison_end + 1],
    coordinates[offset_index],
    coordinates[comparison_end],
  )
}

///|
fn curve_deviation_peak(
  coordinates : ArrayView[@geo.Coordinate],
) -> (Int32, Double)? {
  let count = coordinates.length()
  if count < 3 {
    return Some((0, 0.0))
  }
  let source = coordinates[0]
  let target = coordinates[count - 1]
  let mut previous = deviation_from_segment(source, target, coordinates[1])
  if count == 3 {
    return Some((1, previous))
  }
  let mut peak : (Int32, Double)? = None
  for i in 2..<count {
    let deviation = deviation_from_segment(source, target, coordinates[i])
    match peak {
      None => if deviation < previous { peak = Some((i - 1, previous)) }
      Some(_) => if deviation > previous { return None }
    }
    previous = deviation
  }
  match peak {
    Some(_) => peak
    None => Some((count - 1, 0.0))
  }
}

///|
fn curve_angles_are_valid(
  angles : FixedArray[Double],
  segment_distances : FixedArray[Double],
  segment_length : Double,
  considered_lane_width : Double,
) -> Bool {
  let mut last_was_straight = false
  let mut straight_distance = 0.0.max(
    segment_distances[1] - considered_lane_width,
  )
  // Each pair of adjacent angles advances the distance cursor by one segment.
  for i in 1..<angles.length() {
    let previous = angles[i - 1]
    let current = angles[i]
    let both_turn = @geo.angular_deviation(previous, @model.STRAIGHT_ANGLE) >
      @model.FUZZY_ANGLE_DIFFERENCE &&
      @geo.angular_deviation(current, @model.STRAIGHT_ANGLE) >
      @model.FUZZY_ANGLE_DIFFERENCE
    let switches_direction = (previous > @model.STRAIGHT_ANGLE) ==
      (current < @model.STRAIGHT_ANGLE)
    if both_turn && switches_direction {
      return false
    }
    let is_straight = @geo.angular_deviation(current, @model.STRAIGHT_ANGLE) <
      5.0
    let distance = segment_distances[i + 1]
    if is_straight {
      straight_distance += distance
      if last_was_straight && straight_distance > 0.3 * segment_length {
        return false
      }
    } else if straight_distance > 0.3 * segment_length {
      return false
    } else {
      straight_distance = distance
    }
    last_was_straight = is_straight
  }
  true
}

///|
fn is_curve(
  coordinates : ArrayView[@geo.Coordinate],
  segment_distances : FixedArray[Double],
  segment_length : Double,
  considered_lane_width : Double,
  flags : @model.NodeBasedEdgeClassification,
) -> Bool {
  // Curve detection takes at least three coordinates.
  if flags.roundabout {
    return true
  }
  let last = coordinates.length() - 1
  let front = coordinates[0]
  let back = coordinates[last]
  let begin_bearing = @geo.bearing(front, coordinates[1])
  let end_bearing = @geo.bearing(coordinates[last - 1], back)
  let total_angle = @geo.angular_deviation(begin_bearing, end_bearing)
  if !(total_angle > 0.5 * @model.NARROW_TURN_ANGLE) {
    return false
  }
  if last > 2 {
    let ccw = @geo.is_ccw(front, back, coordinates[1])
    for i in 2..<last {
      if @geo.is_ccw(front, back, coordinates[i]) != ccw {
        return false
      }
    }
  }
  guard curve_deviation_peak(coordinates)
    is Some((peak_index, maximum_deviation)) else {
    return false
  }
  let mut distance_to_peak = 0.0
  for i in 0..<=peak_index {
    distance_to_peak += segment_distances[i]
  }
  if (
      distance_to_peak <= 0.35 * segment_length ||
      maximum_deviation <
      (0.3 * considered_lane_width).max(0.5 * @model.ASSUMED_LANE_WIDTH)
    ) &&
    segment_length > LOOKAHEAD_DISTANCE_WITHOUT_LANES {
    return false
  }
  let angles = FixedArray::makei(last - 1, i => {
    @geo.compute_angle(coordinates[i], coordinates[i + 1], coordinates[i + 2])
  })
  let curve_is_valid = curve_angles_are_valid(
    angles, segment_distances, segment_length, considered_lane_width,
  )
  segment_length > 2.0 * considered_lane_width && curve_is_valid
}

///|
/// Select the representative point from a precomputed road geometry.
pub fn CoordinateExtractor::extract_representative_coordinate(
  self : CoordinateExtractor,
  intersection_node : @base.NodeID,
  turn_edge : @base.EdgeID,
  traversed_in_reverse : Bool,
  to_node : @base.NodeID,
  intersection_lanes : Byte,
  coordinates : ArrayView[@geo.Coordinate],
) -> @geo.Coordinate {
  if intersection_node == to_node {
    // A small self-loop uses the second coordinate.
    return coordinates[1]
  }
  if coordinates.length() <= 2 {
    return coordinates[coordinates.length() - 1]
  }
  let skipping_inaccuracies_distance = 2.0
  let flags = @model.get_edge_data(self.node_based_graph, turn_edge).flags
  if flags.roundabout || flags.circular {
    return self.extract_coordinate_at_length(
      skipping_inaccuracies_distance, coordinates,
    )
  }
  let start_node = if traversed_in_reverse {
    to_node
  } else {
    intersection_node
  }
  let turn_coordinate = self.node_coordinates.view()[start_node.reinterpret_as_int()]
  let road = flags.road_classification
  if road.is_low_priority_road_class() {
    let trimmed = self.trim_coordinates_to_length(
      coordinates,
      LOOKAHEAD_DISTANCE_WITHOUT_LANES,
    )
    let last = trimmed[trimmed.length() - 1]
    if trimmed.length() > 2 &&
      @geo.great_circle_distance(turn_coordinate, trimmed[1]) <
      @model.ASSUMED_LANE_WIDTH {
      let initial_distance = @geo.great_circle_distance(
        turn_coordinate,
        trimmed[1],
      )
      let total_distance = @geo.great_circle_distance(turn_coordinate, last)
      if initial_distance > @model.ASSUMED_LANE_WIDTH &&
        total_distance > initial_distance {
        return self.get_corrected_coordinate(turn_coordinate, trimmed[1], last)
      }
    }
    return last
  }
  let first_distance = @geo.great_circle_distance(
    coordinates[0],
    coordinates[1],
  )
  let lane_count = if intersection_lanes == 0 {
    ASSUMED_LANE_COUNT
  } else {
    intersection_lanes
  }
  let considered_lanes = offset_correction_factor(road) *
    lane_count.to_int().to_double()
  let required_distance = considered_lanes * @model.ASSUMED_LANE_WIDTH +
    LOOKAHEAD_DISTANCE_WITHOUT_LANES
  if first_distance > required_distance {
    return coordinates[1]
  }
  let lookahead_distance = FAR_LOOKAHEAD_DISTANCE +
    considered_lanes * @model.ASSUMED_LANE_WIDTH
  let segment_distances = self.prepare_length_cache(
    coordinates, lookahead_distance,
  )
  let trimmed = self.trim_coordinates_to_length(
    coordinates,
    lookahead_distance,
    length_cache=segment_distances,
  )
  let coordinates = trimmed[:]
  let cache_last = segment_distances.length() - 1
  segment_distances[cache_last] = segment_distances[cache_last].min(
    lookahead_distance,
  )
  // The cache and the trimmed coordinates have the same length.
  let mut total_distance = 0.0
  for i in 0..<segment_distances.length() {
    total_distance += segment_distances[i]
  }
  let front = coordinates[0]
  let last = coordinates[coordinates.length() - 1]
  if coordinates.length() == 2 ||
    total_distance <= skipping_inaccuracies_distance {
    return last
  }
  if max_deviation(coordinates, front, last) < 0.5 * @model.ASSUMED_LANE_WIDTH {
    if front == last {
      return self.extract_coordinate_at_length(
        skipping_inaccuracies_distance, coordinates,
      )
    }
    return last
  }
  let (straight_index, straight_distance) = straight_prefix(
    coordinates, segment_distances,
  )
  if straight_distance >= required_distance {
    return self.extract_coordinate_at_length_with_cache(
      5.0, coordinates, segment_distances,
    )
  }
  let (regression_start, regression_end) = self.regression_line(coordinates)
  if max_deviation(coordinates, regression_start, regression_end) <
    0.35 * @model.ASSUMED_LANE_WIDTH {
    let projected_front = project_coordinate(
      regression_start, regression_end, front,
    )
    let projected_back = project_coordinate(
      regression_start, regression_end, last,
    )
    return self.get_corrected_coordinate(
      turn_coordinate, projected_front, projected_back,
    )
  }
  // Try the lane offset before testing for a curve.
  if is_direct_offset(
      coordinates,
      straight_index,
      straight_distance,
      total_distance,
      segment_distances,
      considered_lanes.to_int().to_byte(),
    ) {
    let offset_index = straight_index.max(1)
    return self.get_corrected_coordinate(
      turn_coordinate,
      coordinates[offset_index],
      coordinates[offset_index + 1],
    )
  }
  if is_curve(
      coordinates,
      segment_distances,
      total_distance,
      considered_lanes * @model.ASSUMED_LANE_WIDTH,
      flags,
    ) {
    if total_distance <= skipping_inaccuracies_distance {
      return last
    }
    let head_coordinates = self.trim_coordinates_to_length(
      coordinates,
      3.0 * skipping_inaccuracies_distance,
      length_cache=segment_distances,
    )
    let head_index = head_coordinates.length() - 1
    let vector_head = head_coordinates[head_index]
    let trimmed_distances = FixedArray::makei(head_coordinates.length(), i => {
      segment_distances[i]
    })
    trimmed_distances[head_index] = @geo.great_circle_distance(
      head_coordinates[head_index - 1],
      vector_head,
    )
    let base_coordinates = self.trim_coordinates_to_length(
      head_coordinates[:],
      2.0 * skipping_inaccuracies_distance,
      length_cache=trimmed_distances,
    )
    return self.get_corrected_coordinate(
      turn_coordinate,
      base_coordinates[base_coordinates.length() - 1],
      vector_head,
    )
  }
  let trimming_length = 0.8 * (considered_lanes * @model.ASSUMED_LANE_WIDTH)
  let tail = self.trim_coordinates_by_length_front(
    coordinates,
    0.8 * trimming_length,
  )
  if tail.length() >= 2 && total_distance >= trimming_length + 2.0 {
    let (tail_start, tail_end) = self.regression_line(tail[:])
    if max_deviation(tail[:], tail_start, tail_end) <
      0.5 * @model.ASSUMED_LANE_WIDTH {
      return self.get_corrected_coordinate(
        turn_coordinate, tail_start, tail_end,
      )
    }
  }
  let result = self.extract_coordinate_at_length_with_cache(
    LOOKAHEAD_DISTANCE_WITHOUT_LANES,
    coordinates,
    segment_distances,
  )
  if result != turn_coordinate {
    return result
  }
  // A tiny loop may return to the turn coordinate at the lookahead distance.
  for coordinate in coordinates {
    if coordinate != turn_coordinate {
      return coordinate
    }
  }
  result
}
