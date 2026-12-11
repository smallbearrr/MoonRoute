// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/assemble_geometry.hpp

///|
priv struct FacadeCoordinateLookup {
  facade : &@datafacade.BaseDataFacade
}

///|
impl @engine_types.CoordinateLookup for FacadeCoordinateLookup with fn get_coordinate_of_node(
  self,
  node,
) {
  self.facade.get_coordinate_of_node(node)
}

///|
fn path_coordinate(
  facade : &@datafacade.BaseDataFacade,
  point : @engine_types.PathData,
) -> @geo.Coordinate {
  @engine_types.coordinate_of(FacadeCoordinateLookup::{ facade, }, point)
}

///|
fn path_turn_instruction(
  facade : &@datafacade.BaseDataFacade,
  point : @engine_types.PathData,
) -> @model.TurnInstruction raise @base.DisabledDatasetException {
  match point.turn_edge {
    Some(edge) => facade.get_turn_instruction_for_edge_id(edge)
    None => @model.TurnInstruction::no_turn()
  }
}

///|
pub fn assembleGeometry(
  facade : &@datafacade.BaseDataFacade,
  leg_data : ArrayView[@engine_types.PathData],
  source_node : @engine_types.PhantomNode,
  target_node : @engine_types.PhantomNode,
  reversed_source : Bool,
  reversed_target : Bool,
) -> LegGeometry raise @base.DisabledDatasetException {
  let locations : Array[@geo.Coordinate] = [source_node.location]
  let segment_distances : Array[Double] = []
  let segment_offsets : Array[Int32] = [0]
  let annotations : Array[Annotation] = []
  let node_ids : Array[@base.NodeID] = []
  let source_node_id = if reversed_source {
    source_node.reverse_segment_id.id
  } else {
    source_node.forward_segment_id.id
  }
  let source_geometry_id = facade.get_geometry_index(source_node_id).id
  let source_geometry = facade.get_uncompressed_forward_geometry(
    source_geometry_id,
  )
  let source_position = source_node.fwd_segment_position.to_int() +
    (if reversed_source { 1 } else { 0 })
  node_ids.push(source_geometry.get(source_position))
  let mut cumulative_distance = 0.0
  let mut previous_coordinate = source_node.location
  for point in leg_data {
    let coordinate = path_coordinate(facade, point)
    let current_distance = @geo.great_circle_distance(
      previous_coordinate, coordinate,
    )
    cumulative_distance = cumulative_distance + current_distance
    let has_turn = path_turn_instruction(facade, point).turn_type() !=
      @model.NoTurn
    if has_turn {
      segment_distances.push(cumulative_distance)
      segment_offsets.push(locations.length())
      cumulative_distance = 0.0
    }
    previous_coordinate = coordinate
    let node_id = point.turn_via_node
    // Repeated coordinates can still carry annotations for distinct nodes or turns.
    if node_id != node_ids[node_ids.length() - 1] ||
      coordinate != locations[locations.length() - 1] ||
      has_turn {
      annotations.push({
        distance: current_distance,
        duration: @base.from_alias(
          point.duration_until_turn - point.duration_of_turn,
        ).to_double() /
        10.0,
        weight: @base.from_alias(point.weight_until_turn - point.weight_of_turn).to_double() /
        facade.get_weight_multiplier(),
        datasource: point.datasource_id,
      })
      locations.push(coordinate)
      node_ids.push(node_id)
    }
  }
  let current_distance = @geo.great_circle_distance(
    previous_coordinate,
    target_node.location,
  )
  cumulative_distance = cumulative_distance + current_distance
  segment_distances.push(cumulative_distance)
  let target_node_id = if reversed_target {
    target_node.reverse_segment_id.id
  } else {
    target_node.forward_segment_id.id
  }
  let target_geometry_id = facade.get_geometry_index(target_node_id).id
  let datasources = facade.get_uncompressed_forward_datasources(
    target_geometry_id,
  )
  let target_duration = if reversed_target {
    target_node.reverse_duration
  } else {
    target_node.forward_duration
  }
  let target_weight = if reversed_target {
    target_node.reverse_weight
  } else {
    target_node.forward_weight
  }
  let (duration, weight) = if annotations.is_empty() {
    let source_duration = if reversed_source {
      source_node.reverse_duration
    } else {
      source_node.forward_duration
    }
    let source_weight = if reversed_source {
      source_node.reverse_weight
    } else {
      source_node.forward_weight
    }
    let duration = @base.from_alias(target_duration - source_duration)
      .abs()
      .to_double() /
      10.0
    let weight = @base.from_alias(target_weight - source_weight)
      .abs()
      .to_double() /
      facade.get_weight_multiplier()
    @base.assertion(
      duration >= 0.0,
      "local annotation duration must be nonnegative",
    )
    @base.assertion(
      weight >= 0.0,
      "local annotation weight must be nonnegative",
    )
    (duration, weight)
  } else {
    (
      @base.from_alias(target_duration).to_double() / 10.0,
      @base.from_alias(target_weight).to_double() /
      facade.get_weight_multiplier(),
    )
  }
  annotations.push({
    distance: current_distance,
    duration,
    weight,
    datasource: datasources.get(target_node.fwd_segment_position.to_int()),
  })
  segment_offsets.push(locations.length())
  locations.push(target_node.location)
  let target_position = target_node.fwd_segment_position.to_int() +
    (if reversed_target { 0 } else { 1 })
  let target_geometry = facade.get_uncompressed_forward_geometry(
    target_geometry_id,
  )
  node_ids.push(target_geometry.get(target_position))
  @base.assertion(
    segment_distances.length() == segment_offsets.length() - 1,
    "segment offsets and distances must agree",
  )
  @base.assertion(
    locations.length() > segment_distances.length(),
    "each segment must have a location",
  )
  @base.assertion(
    annotations.length() == locations.length() - 1,
    "annotation count must match geometry",
  )
  { locations, segment_offsets, segment_distances, node_ids, annotations, }
}
