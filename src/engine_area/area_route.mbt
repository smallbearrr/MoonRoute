// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/area_route.hpp, src/engine/area_route.cpp

///|
const SAME_PLACE_METRES : Double = 0.5

///|
const WORTH_REPLACING_METRES : Double = 1.0

///|
const DEFAULT_WALKING_SPEED : Double = 1.4

///|
fn round_area_cost(value : Double) -> Int32 {
  let magnitude = value.abs()
  let whole = magnitude.floor()
  let rounded = if magnitude - whole >= 0.5 { whole + 1.0 } else { whole }
  let signed = if value < 0.0 { -rounded } else { rounded }
  signed.to_int64().to_int()
}

///|
fn walk_cost(
  seconds : Double,
  multiplier : Double,
) -> (@base.EdgeWeight, @base.EdgeDuration) {
  (
    @base.to_alias(round_area_cost(seconds * multiplier)),
    @base.to_alias(round_area_cost(seconds * 10.0)),
  )
}

///|
fn geodesic_across(
  facade : &@engine_datafacade.BaseDataFacade,
  from : @geo.Coordinate,
  to : @geo.Coordinate,
) -> (@model.AreaPolygonSegment, Geodesic)? {
  let here = facade.get_open_areas_at(from)
  if here.is_empty() {
    return None
  }
  let there = facade.get_open_areas_at(to)
  if there.is_empty() {
    return None
  }
  let ordered_areas = here.copy()
  ordered_areas.sort_by((lhs, rhs) => {
    lhs.vertices_offset.compare(rhs.vertices_offset)
  })
  for area in ordered_areas {
    if !there.any(other => other.vertices_offset == area.vertices_offset) {
      continue
    }
    let rings = facade.get_open_area_rings(area)
    if geodesic_between(
        facade.get_check_sum(),
        area.vertices_offset.to_uint64(),
        rings[:],
        from,
        to,
      )
      is Some(path) {
      return Some((area, path))
    }
  }
  None
}

///|
fn named_segment(phantom : @engine_types.PhantomNode) -> @base.NodeID {
  if phantom.forward_segment_id.id != @base.SPECIAL_SEGMENTID {
    phantom.forward_segment_id.id
  } else {
    phantom.reverse_segment_id.id
  }
}

///|
fn node_at(
  facade : &@engine_datafacade.BaseDataFacade,
  vertex : @geo.Coordinate,
) -> @base.NodeID? {
  for
    found in facade.nearest_phantom_nodes(
      vertex,
      8,
      Some(1.0),
      None,
      @geo.Approach::UNRESTRICTED,
    ) {
    let segment = named_segment(found.phantom_node)
    if segment == @base.SPECIAL_SEGMENTID {
      continue
    }
    let geometry = facade.get_geometry_index(segment)
    for node in facade.get_uncompressed_forward_geometry(geometry.id) {
      if @geo.great_circle_distance(facade.get_coordinate_of_node(node), vertex) <
        SAME_PLACE_METRES {
        return Some(node)
      }
    }
  }
  None
}

///|
fn report_waypoint(
  waypoints : ArrayView[@engine_types.PhantomNodeCandidates?],
  index : Int32,
  location : @geo.Coordinate,
) -> Unit {
  if waypoints.get(index) is Some(Some(candidates)) && !candidates.is_empty() {
    candidates[0] = { ..candidates[0], location, }
  }
}

///|
fn area_path_step(
  named : @base.NodeID,
  node : @base.NodeID,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
) -> @engine_types.PathData {
  @engine_types.PathData::new(
    named,
    node,
    weight,
    @base.to_alias(0),
    duration,
    @base.to_alias(0),
    0,
    None,
  )
}

///|
fn replace_leg_with_geodesic(
  facade : &@engine_datafacade.BaseDataFacade,
  route : @engine_types.InternalRouteResult,
  leg : Int32,
  waypoints : ArrayView[@engine_types.PhantomNodeCandidates?],
  multiplier : Double,
) -> Bool {
  let endpoints = route.leg_endpoints[leg]
  let from = endpoints.source_phantom.input_location
  let to = endpoints.target_phantom.input_location
  if !from.is_valid() || !to.is_valid() {
    return false
  }
  guard geodesic_across(facade, from, to) is Some((area, geodesic)) else {
    return false
  }
  if geodesic.length < WORTH_REPLACING_METRES {
    return false
  }

  // Every bend must resolve to a graph node before the leg can be replaced.
  let bends = Array(capacity=geodesic.bends.length())
  for bend in geodesic.bends {
    guard node_at(facade, bend) is Some(node) else { return false }
    bends.push(node)
  }

  let path = route.unpacked_path_segments[leg]
  path.clear()
  let named = named_segment(endpoints.source_phantom)
  let mut previous = from
  for i, node in bends {
    let bend = geodesic.bends[i]
    let seconds = @geo.great_circle_distance(previous, bend) /
      area.walking_speed
    let (weight, duration) = walk_cost(seconds, multiplier)
    path.push(area_path_step(named, node, weight, duration))
    previous = bend
  }

  // Leg assembly accounts for the last stretch through the target phantom.
  let last_distance = @geo.great_circle_distance(previous, to)
  let (last_weight, last_duration) = walk_cost(
    last_distance / area.walking_speed,
    multiplier,
  )
  route.leg_endpoints[leg] = {
    source_phantom: {
      ..endpoints.source_phantom,
      location: from,
      forward_weight: @base.to_alias(0),
      forward_duration: @base.to_alias(0),
      forward_distance: @base.to_alias(0.0F),
    },
    target_phantom: {
      ..endpoints.target_phantom,
      location: to,
      forward_weight: last_weight,
      forward_duration: last_duration,
      forward_distance: @base.to_alias(@float.Float::from_double(last_distance)),
    },
  }
  route.source_traversed_in_reverse[leg] = false
  route.target_traversed_in_reverse[leg] = false
  report_waypoint(waypoints, leg, from)
  report_waypoint(waypoints, leg + 1, to)
  true
}

///|
fn walked_area_vertex(
  facade : &@engine_datafacade.BaseDataFacade,
  phantom : @engine_types.PhantomNode,
) -> @base.NodeID? {
  if phantom.input_location.is_valid() &&
    phantom.input_location != phantom.location &&
    !facade.get_open_areas_at(phantom.input_location).is_empty() {
    node_at(facade, phantom.location)
  } else {
    None
  }
}

///|
fn approach_cost(
  facade : &@engine_datafacade.BaseDataFacade,
  phantom : @engine_types.PhantomNode,
  multiplier : Double,
) -> (@base.EdgeWeight, @base.EdgeDuration) {
  let areas = facade.get_open_areas_at(phantom.input_location)
  let speed = if areas.is_empty() {
    DEFAULT_WALKING_SPEED
  } else {
    areas[0].walking_speed
  }
  let distance = @geo.great_circle_distance(
    phantom.input_location,
    phantom.location,
  )
  walk_cost(distance / speed, multiplier)
}

///|
/// Replaces legs contained in an open area with their geodesic. Includes walks
/// to and from area vertices in the geometry of the remaining legs.
pub fn use_geodesic_where_shorter(
  facade : &@engine_datafacade.BaseDataFacade,
  route : @engine_types.InternalRouteResult,
  waypoints : ArrayView[@engine_types.PhantomNodeCandidates?],
) -> Unit {
  if !route.is_valid() {
    return
  }
  let multiplier = facade.get_weight_multiplier()
  let mut replaced = false
  for leg in 0..<route.leg_endpoints.length() {
    if replace_leg_with_geodesic(facade, route, leg, waypoints, multiplier) {
      replaced = true
    }
  }

  for leg in 0..<route.leg_endpoints.length() {
    let endpoints = route.leg_endpoints[leg]
    let path = route.unpacked_path_segments[leg]
    let source = endpoints.source_phantom
    let target = endpoints.target_phantom
    if walked_area_vertex(facade, source) is Some(vertex) {
      let (weight, duration) = approach_cost(facade, source, multiplier)
      path.insert(
        0,
        area_path_step(named_segment(source), vertex, weight, duration),
      )
      route.leg_endpoints[leg] = {
        ..endpoints,
        source_phantom: { ..source, location: source.input_location, },
      }
      report_waypoint(waypoints, leg, source.input_location)
      replaced = true
    }
    if walked_area_vertex(facade, target) is Some(vertex) {
      let reverse = route.target_traversed_in_reverse[leg]
      let (target_weight, target_duration) = if reverse {
        (target.reverse_weight, target.reverse_duration)
      } else {
        (target.forward_weight, target.forward_duration)
      }
      // Move the existing cost of reaching the vertex onto the path.
      path.push(
        area_path_step(
          named_segment(target),
          vertex,
          target_weight,
          target_duration,
        ),
      )
      let (weight, duration) = approach_cost(facade, target, multiplier)
      let moved = { ..target, location: target.input_location, }
      if reverse {
        moved.reverse_weight = weight
        moved.reverse_duration = duration
      } else {
        moved.forward_weight = weight
        moved.forward_duration = duration
      }
      route.leg_endpoints[leg] = {
        ..route.leg_endpoints[leg],
        target_phantom: moved,
      }
      report_waypoint(waypoints, leg + 1, target.input_location)
      replaced = true
    }
  }
  if replaced {
    let mut total = @base.to_alias(0)
    for leg, endpoints in route.leg_endpoints {
      for step in route.unpacked_path_segments[leg] {
        total = total + step.weight_until_turn
      }
      total = total + endpoints.target_phantom.forward_weight
    }
    route.shortest_path_weight = total
  }
}

///|
/// Replaces table cells whose endpoints share an open area with the geodesic
/// duration in deciseconds and, when requested, the distance in metres. Empty
/// source or destination lists select every coordinate in order.
pub fn use_geodesic_in_table(
  facade : &@engine_datafacade.BaseDataFacade,
  coordinates : ArrayView[@geo.Coordinate],
  sources : ArrayView[Int32],
  destinations : ArrayView[Int32],
  durations : Array[@base.EdgeDuration],
  distances : Array[@base.EdgeDistance],
) -> Unit {
  let rows = if sources.is_empty() {
    coordinates.length()
  } else {
    sources.length()
  }
  let columns = if destinations.is_empty() {
    coordinates.length()
  } else {
    destinations.length()
  }
  if durations.length() != rows * columns {
    return
  }
  for row in 0..<rows {
    let from = coordinates[if sources.is_empty() { row } else { sources[row] }]
    if facade.get_open_areas_at(from).is_empty() {
      continue
    }
    for column in 0..<columns {
      let to = coordinates[if destinations.is_empty() {
          column
        } else {
          destinations[column]
        }]
      if geodesic_across(facade, from, to) is Some((area, geodesic)) {
        let cell = row * columns + column
        durations[cell] = @base.to_alias(
          round_area_cost(geodesic.length / area.walking_speed * 10.0),
        )
        if !distances.is_empty() {
          distances[cell] = @base.to_alias(
            @float.Float::from_double(geodesic.length),
          )
        }
      }
    }
  }
}
