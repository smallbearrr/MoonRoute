// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/area_snapping.hpp, src/engine/area_snapping.cpp

///|
/// Determines which direction can leave or reach a vertex. Via points
/// use the departure direction.
#derive(Eq, Debug)
pub(all) enum ApproachRole {
  Departure
  Arrival
  Via
}

///|
fn project_rings(rings : ArrayView[ArrayView[@geo.Coordinate]]) -> Array[Ring] {
  let views = Array(capacity=rings.length())
  for ring in rings {
    let points = Array(capacity=ring.length())
    for coordinate in ring {
      points.push(project(coordinate))
    }
    views.push(points[:])
  }
  views
}

///|
fn vertex_at(
  rings : ArrayView[ArrayView[@geo.Coordinate]],
  index : Int32,
) -> @geo.Coordinate {
  let mut remaining = index
  for ring in rings {
    if remaining < ring.length() {
      return ring[remaining]
    }
    remaining -= ring.length()
  }
  @geo.Coordinate::new(
    @geo.FixedLongitude(-2147483648),
    @geo.FixedLatitude(-2147483648),
  )
}

///|
fn at_vertex(
  phantom : @engine_types.PhantomNode,
  forward : Bool,
  from : @geo.Coordinate,
  vertex : @geo.Coordinate,
  walking_speed : Double,
  weight_multiplier : Double,
) -> @engine_types.PhantomNode {
  let candidate = { ..phantom, }
  let metres = @geo.great_circle_distance(from, vertex)
  let (weight, duration) = walk_cost(metres / walking_speed, weight_multiplier)
  candidate.approach_weight = weight
  candidate.approach_duration = duration
  candidate.approach_distance = @base.to_alias(
    @float.Float::from_double(metres),
  )
  // Keep both identifiers for waypoint naming and enable only the
  // direction that identifies this candidate.
  if forward {
    candidate.reverse_segment_id = @base.SegmentID::new(
      phantom.reverse_segment_id.id,
      false,
    )
  } else {
    candidate.forward_segment_id = @base.SegmentID::new(
      phantom.forward_segment_id.id,
      false,
    )
  }
  candidate.input_location = from
  candidate
}

///|
/// Creates graph candidates at visible, reachable vertices for a point inside an open area.
pub fn snap_inside_open_area(
  facade : &@engine_datafacade.BaseDataFacade,
  coordinate : @geo.Coordinate,
  approach : @geo.Approach,
  role : ApproachRole,
) -> @engine_types.PhantomNodeCandidates? {
  let areas = facade.get_open_areas_at(coordinate)
  if areas.is_empty() {
    return None
  }
  let ordered_areas = areas.copy()
  ordered_areas.sort_by(fn(lhs, rhs) {
    lhs.vertices_offset.compare(rhs.vertices_offset)
  })
  let point = project(coordinate)
  let weight_multiplier = facade.get_weight_multiplier()
  let arriving = role == Arrival
  for area in ordered_areas {
    let rings = facade.get_open_area_rings(area)
    if rings.is_empty() {
      continue
    }
    let projected = project_rings(rings[:])
    if !inside_area(point, projected[:]) {
      continue
    }
    let candidates : @engine_types.PhantomNodeCandidates = []
    let claimed_nodes : Array[UInt32] = []
    for index in visible_vertices(point, projected[:]) {
      let vertex = vertex_at(rings[:], index)
      let found_nodes = facade.nearest_phantom_nodes(
        vertex,
        8,
        Some(1.0),
        None,
        approach,
      )
      for found in found_nodes {
        let phantom = found.phantom_node
        if @geo.great_circle_distance(phantom.location, vertex) >
          SAME_PLACE_METRES {
          continue
        }
        let forward_usable = if arriving {
          phantom.is_valid_forward_target()
        } else {
          phantom.is_valid_forward_source()
        }
        let reverse_usable = if arriving {
          phantom.is_valid_reverse_target()
        } else {
          phantom.is_valid_reverse_source()
        }
        let forward_at_vertex = if arriving {
          phantom.reverse_weight == @base.to_alias(0)
        } else {
          phantom.forward_weight == @base.to_alias(0)
        }
        let reverse_at_vertex = if arriving {
          phantom.forward_weight == @base.to_alias(0)
        } else {
          phantom.reverse_weight == @base.to_alias(0)
        }
        if forward_usable &&
          forward_at_vertex &&
          !claimed_nodes.contains(phantom.forward_segment_id.id) {
          claimed_nodes.push(phantom.forward_segment_id.id)
          candidates.push(
            at_vertex(
              phantom,
              true,
              coordinate,
              vertex,
              area.walking_speed,
              weight_multiplier,
            ),
          )
        }
        if reverse_usable &&
          reverse_at_vertex &&
          !claimed_nodes.contains(phantom.reverse_segment_id.id) {
          claimed_nodes.push(phantom.reverse_segment_id.id)
          candidates.push(
            at_vertex(
              phantom,
              false,
              coordinate,
              vertex,
              area.walking_speed,
              weight_multiplier,
            ),
          )
        }
      }
    }
    if candidates.is_empty() {
      continue
    }
    return Some(candidates)
  }
  None
}
