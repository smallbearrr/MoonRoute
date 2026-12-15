// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/tile_turns.hpp, src/engine/routing_algorithms/tile_turns.cpp
// Original copyright notice retained below.

///|
pub using @engine_datafacade {type RTreeLeaf}

///|
pub(all) struct TurnData {
  coordinate : @geo.Coordinate
  in_angle : Int32
  turn_angle : Int32
  weight : @base.EdgeWeight
  duration : @base.EdgeDuration
  turn_instruction : @model.TurnInstruction
}

///|
priv struct TileSegment {
  target_node : @base.NodeID
  edge_based_node : @base.NodeID
}

///|
fn insert_tile_segment(
  graph : @sorted_map.SortedMap[@base.NodeID, Array[TileSegment]],
  from : @base.NodeID,
  to : @base.NodeID,
  edge_based_node : @base.NodeID,
) -> Unit {
  let segment : TileSegment = { target_node: to, edge_based_node, }
  match graph.get(from) {
    Some(outgoing) => outgoing.push(segment)
    None => graph[from] = [segment]
  }
}

///|
fn[Facade : @engine_datafacade.BaseDataFacade] record_tile_geometry(
  facade : Facade,
  geometries : Map[@base.NodeID, @base.GeometryID],
  edge : RTreeLeaf,
  segment : @base.SegmentID,
  forward : Bool,
) -> Unit {
  let id = facade.get_geometry_index(edge.forward_segment_id.id).id
  match geometries.get(segment.id) {
    Some(previous) =>
      @base.assertion(
        previous.forward == forward && previous.id == id,
        "Inconsistent tile segment geometry",
      )
    None => geometries[segment.id] = @base.GeometryID::new(id, forward)
  }
}

///|
fn[Facade : @engine_datafacade.BaseDataFacade] generate_turns(
  facade : Facade,
  edges : ArrayView[RTreeLeaf],
  sorted_edge_indexes : ArrayView[Int32],
  find_turn : (@base.NodeID, @base.NodeID) -> @base.EdgeID?,
) -> Array[TurnData] raise @base.DisabledDatasetException {
  let geometries : Map[@base.NodeID, @base.GeometryID] = Map([])
  let graph : @sorted_map.SortedMap[@base.NodeID, Array[TileSegment]] = @sorted_map.SortedMap([],
  )
  for index in sorted_edge_indexes {
    let edge = edges[index]
    if edge.forward_segment_id.enabled {
      insert_tile_segment(graph, edge.u, edge.v, edge.forward_segment_id.id)
      record_tile_geometry(
        facade,
        geometries,
        edge,
        edge.forward_segment_id,
        true,
      )
    }
    if edge.reverse_segment_id.enabled {
      insert_tile_segment(graph, edge.v, edge.u, edge.reverse_segment_id.id)
      record_tile_geometry(
        facade,
        geometries,
        edge,
        edge.reverse_segment_id,
        false,
      )
    }
  }

  // Visit start nodes in ascending order so tile encoding is deterministic.
  let turns : Array[TurnData] = []
  for start, approaches in graph.iter2() {
    for approach in approaches {
      guard graph.get(approach.target_node) is Some(exits) else { continue }
      for exit in exits {
        // Continuing along the same edge or making a U-turn adds no tile turn.
        if approach.edge_based_node == exit.edge_based_node ||
          start == exit.target_node {
          continue
        }
        guard find_turn(approach.edge_based_node, exit.edge_based_node)
          is Some(turn_id) else {
          continue
        }
        let weight = facade.get_weight_penalty_for_edge_id(turn_id)
        let duration = facade.get_duration_penalty_for_edge_id(turn_id)
        let turn_instruction = facade.get_turn_instruction_for_edge_id(turn_id)
        let from = facade.get_coordinate_of_node(start)
        let via = facade.get_coordinate_of_node(approach.target_node)
        let to = facade.get_coordinate_of_node(exit.target_node)
        let in_angle = @geo.bearing(from, via).to_int()
        let exit_bearing = @geo.bearing(via, to).to_int()
        let mut turn_angle = exit_bearing - in_angle
        while turn_angle > 180 {
          turn_angle -= 360
        }
        while turn_angle < -180 {
          turn_angle += 360
        }
        turns.push({
          coordinate: via,
          in_angle,
          turn_angle,
          weight: @base.to_alias(weight.value().to_int()),
          duration: @base.to_alias(duration.value().to_int()),
          turn_instruction,
        })
      }
    }
  }
  turns
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] get_tile_turns_ch(
  facade : Facade,
  edges : ArrayView[RTreeLeaf],
  sorted_edge_indexes : ArrayView[Int32],
) -> Array[TurnData] raise @base.DisabledDatasetException {
  generate_turns(facade, edges, sorted_edge_indexes, (approach, exit) => {
    let forward = @engine_datafacade.CHAlgorithmDataFacade::find_smallest_edge(
      facade,
      approach,
      exit,
      data => data.forward != 0 && !data.shortcut,
    )
    let edge = if forward == @base.SPECIAL_EDGEID {
      @engine_datafacade.CHAlgorithmDataFacade::find_smallest_edge(
        facade,
        exit,
        approach,
        data => data.backward != 0 && !data.shortcut,
      )
    } else {
      forward
    }
    if edge == @base.SPECIAL_EDGEID {
      None
    } else {
      let data = @engine_datafacade.CHAlgorithmDataFacade::get_edge_data(
        facade, edge,
      )
      @base.assertion(!data.shortcut, "Tile turn must be a direct edge")
      Some(data.turn_id)
    }
  })
}

///|
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] get_tile_turns_mld(
  facade : Facade,
  edges : ArrayView[RTreeLeaf],
  sorted_edge_indexes : ArrayView[Int32],
) -> Array[TurnData] raise @base.DisabledDatasetException {
  generate_turns(facade, edges, sorted_edge_indexes, (approach, exit) => {
    let edge = @engine_datafacade.MLDAlgorithmDataFacade::find_edge(
      facade, approach, exit,
    )
    if edge == @base.SPECIAL_EDGEID {
      None
    } else {
      Some(
        @engine_datafacade.MLDAlgorithmDataFacade::get_edge_data(facade, edge).base.turn_id,
      )
    }
  })
}
