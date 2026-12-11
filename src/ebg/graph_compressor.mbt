// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/graph_compressor.hpp, src/extractor/graph_compressor.cpp

///|
pub type EdgeData = @model.NodeBasedEdgeData

///|
pub struct GraphCompressor {}

///|
pub fn GraphCompressor::new() -> GraphCompressor {
  GraphCompressor::{ }
}

///|
priv struct EdgePenalties {
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
}

///|
const SECOND_TO_DECISECOND : Double = 10.0

///|
fn select_annotation(
  annotations : ArrayView[@model.NodeBasedEdgeAnnotation],
  front : @base.AnnotationID,
  back : @base.AnnotationID,
) -> @base.AnnotationID {
  if annotations[back.reinterpret_as_int()].lane_description_id ==
    @base.INVALID_LANE_DESCRIPTIONID {
    front
  } else {
    back
  }
}

///|
fn add_edge_costs(
  to : EdgeData,
  from : EdgeData,
  penalties : EdgePenalties,
) -> Unit {
  to.weight = to.weight + from.weight
  to.duration = to.duration + from.duration
  to.distance = to.distance + from.distance
  to.weight = to.weight + penalties.weight
  to.duration = to.duration + penalties.duration
}

///|
fn print_compression_statistics(
  graph : @model.NodeBasedDynamicGraph,
  original_nodes : Int32,
  original_edges : Int32,
) -> Unit {
  let mut remaining_nodes = 0
  let mut remaining_edges = 0
  for index in 0..<original_nodes {
    let degree = @model.get_out_degree(graph, index.reinterpret_as_uint())
    if degree > 0 {
      remaining_nodes += 1
      remaining_edges += degree
    }
  }
  @base.Log::new(LogInfo)
  .write(
    "Node compression ratio: \{remaining_nodes.to_double() / original_nodes.to_double()}",
  )
  .flush()
  @base.Log::new(LogInfo)
  .write(
    "Edge compression ratio: \{remaining_edges.to_double() / original_edges.to_double()}",
  )
  .flush()
}

///|
/// Contracts compatible degree-two nodes in place and retains their geometry.
/// Pass the shared state of `scripting_environment` as `scripting_state`.
pub fn GraphCompressor::compress(
  _self : GraphCompressor,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  scripting_state : @profile_api.ScriptingEnvironmentState,
  turn_restrictions : Array[@model.TurnRestriction],
  maneuver_overrides : Array[@model.UnresolvedManeuverOverride],
  graph : @model.NodeBasedDynamicGraph,
  annotations : ArrayView[@model.NodeBasedEdgeAnnotation],
  geometry : @model.CompressedEdgeContainer,
) -> Unit raise @base.Exception {
  let original_nodes = @model.get_number_of_nodes(graph)
  let original_edges = @model.get_number_of_edges(graph)
  let turn_paths = TurnPathCompressor::TurnPathCompressor(
    turn_restrictions, maneuver_overrides,
  )

  let incompressible_nodes : Map[@base.NodeID, Unit] = Map([])
  for restriction in turn_restrictions {
    match restriction.turn_path {
      NodePath(path) => incompressible_nodes[path.via] = ()
      WayPath(path) => {
        incompressible_nodes[path.via[0]] = ()
        incompressible_nodes[path.via[path.via.length() - 1]] = ()
      }
    }
  }
  for maneuver in maneuver_overrides {
    incompressible_nodes[maneuver.instruction_node] = ()
  }

  let obstacles = scripting_state.obstacle_map
  obstacles.sort()
  let weight_multiplier = scripting_environment
    .get_profile_properties()
    .get_weight_multiplier()
  let no_other_roads : Array[@profile_api.ExtractionTurnLeg] = []
  fn obstacle_penalty(
    from : @base.NodeID,
    via : @base.NodeID,
    to : @base.NodeID,
    from_edge : EdgeData,
    to_edge : EdgeData,
  ) -> EdgePenalties raise @base.Exception {
    let turn = @profile_api.ExtractionTurn::from_edges(
      from,
      via,
      to,
      from_edge,
      to_edge,
      no_other_roads,
      no_other_roads,
      obstacles.any_for(from, via, type_filter=TrafficSignals),
    )
    scripting_environment.process_turn(turn)
    {
      duration: @base.to_alias((turn.duration * SECOND_TO_DECISECOND).to_int()),
      weight: @base.to_alias((turn.weight * weight_multiplier).to_int()),
    }
  }

  let progress_log = @base.UnbufferedLog::new(LogInfo)
  let progress = @base.Percent::new(
    progress_log.log,
    original_nodes.reinterpret_as_uint(),
    is_terminal=@platform.is_stdout_atty,
  )
  let zero_penalty : EdgePenalties = {
    weight: @base.to_alias(0),
    duration: @base.to_alias(0),
  }
  for index in 0..<original_nodes {
    let via = index.reinterpret_as_uint()
    progress.print_status(via)
    if @model.get_out_degree(graph, via) != 2 ||
      obstacles.any_for(@base.SPECIAL_NODEID, via, type_filter=Incompressible) ||
      incompressible_nodes.contains(via) {
      continue
    }

    let first = @model.begin_edges(graph, via)
    let first_id = first.reinterpret_as_uint()
    let second_id = (first + 1).reinterpret_as_uint()
    let (forward2, reverse2) = if @model.get_edge_data(graph, first_id).reversed {
      (second_id, first_id)
    } else {
      (first_id, second_id)
    }
    let to = @model.get_target(graph, forward2)
    let from = @model.get_target(graph, reverse2)
    let forward1 = @model.find_edge(graph, from, via)
    let reverse1 = @model.find_edge(graph, to, via)
    // Both neighbors have mirror edges into the contracted node.
    let f1 = @model.get_edge_data(graph, forward1)
    let f2 = @model.get_edge_data(graph, forward2)
    let r1 = @model.get_edge_data(graph, reverse1)
    let r2 = @model.get_edge_data(graph, reverse2)
    let fa1 = annotations[f1.annotation_data.reinterpret_as_int()]
    let fa2 = annotations[f2.annotation_data.reinterpret_as_int()]
    let ra1 = annotations[r1.annotation_data.reinterpret_as_int()]
    let ra2 = annotations[r2.annotation_data.reinterpret_as_int()]

    if @model.find_edge_in_either_direction(graph, from, to) !=
      @base.SPECIAL_EDGEID ||
      fa1.string_view_id != ra1.string_view_id ||
      fa2.string_view_id != ra2.string_view_id ||
      f1.flags != f2.flags ||
      r1.flags != r2.flags ||
      f1.reversed != f2.reversed ||
      r1.reversed != r2.reversed ||
      !fa1.can_combine_with(fa2) ||
      !ra1.can_combine_with(ra2) {
      continue
    }

    // Prefer lane data closer to the next intersection when it is present.
    f1.annotation_data = select_annotation(
      annotations,
      f1.annotation_data,
      f2.annotation_data,
    )
    r1.annotation_data = select_annotation(
      annotations,
      r1.annotation_data,
      r2.annotation_data,
    )
    f2.annotation_data = select_annotation(
      annotations,
      f2.annotation_data,
      f1.annotation_data,
    )
    r2.annotation_data = select_annotation(
      annotations,
      r2.annotation_data,
      r1.annotation_data,
    )
    if f1.flags.restricted != f2.flags.restricted {
      continue
    }

    // Save the original costs before updating the surviving edges in place.
    let forward_weight = f1.weight
    let next_forward_weight = f2.weight
    let forward_duration = f1.duration
    let next_forward_duration = f2.duration
    let reverse_weight = r1.weight
    let next_reverse_weight = r2.weight
    let reverse_duration = r1.duration
    let next_reverse_duration = r2.duration
    // Mirrored segments have the same distance and all four weights are nonzero.
    let (forward_penalty, reverse_penalty) = if obstacles.any(via) {
      (
        obstacle_penalty(from, via, to, f1, f2),
        obstacle_penalty(to, via, from, r1, r2),
      )
    } else {
      (zero_penalty, zero_penalty)
    }
    add_edge_costs(f1, f2, forward_penalty)
    add_edge_costs(r1, r2, reverse_penalty)
    @model.set_target(graph, forward1, to)
    @model.set_target(graph, reverse1, from)
    // Delete the last slot first so neither removed edge has to move.
    @model.delete_edge(graph, via, first + 1)
    @model.delete_edge(graph, via, first)

    turn_paths.compress(from, via, to)
    obstacles.compress(from, via, to)

    // Keep the two geometry directions aligned when only one penalty is valid.
    let forward_geometry_penalty = if forward_penalty.weight ==
      @base.invalid_edge_weight &&
      reverse_penalty.weight != @base.invalid_edge_weight {
      zero_penalty
    } else {
      forward_penalty
    }
    let reverse_geometry_penalty = if reverse_penalty.weight ==
      @base.invalid_edge_weight &&
      forward_penalty.weight != @base.invalid_edge_weight {
      zero_penalty
    } else {
      reverse_penalty
    }
    geometry.compress_edge(
      forward1,
      forward2,
      via,
      to,
      forward_weight,
      next_forward_weight,
      forward_duration,
      next_forward_duration,
      node_weight_penalty=forward_geometry_penalty.weight,
      node_duration_penalty=forward_geometry_penalty.duration,
    )
    geometry.compress_edge(
      reverse1,
      reverse2,
      via,
      from,
      reverse_weight,
      next_reverse_weight,
      reverse_duration,
      next_reverse_duration,
      node_weight_penalty=reverse_geometry_penalty.weight,
      node_duration_penalty=reverse_geometry_penalty.duration,
    )
  }
  progress_log.flush()

  print_compression_statistics(graph, original_nodes, original_edges)
  for index in 0..<original_nodes {
    let source = index.reinterpret_as_uint()
    for
      slot in @model.begin_edges(graph, source)..<@model.end_edges(
        graph, source,
      ) {
      let edge = slot.reinterpret_as_uint()
      let data = @model.get_edge_data(graph, edge)
      geometry.add_uncompressed_edge(
        edge,
        @model.get_target(graph, edge),
        data.weight,
        data.duration,
      )
    }
  }
}
