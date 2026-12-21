// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/guidance_processing.hpp, src/guidance/guidance_processing.cpp

///|
pub type BearingClassesVector = Array[@base.BearingClassID]

///|
pub type BearingClassesMap = @ds.ConcurrentIDMap[@model.BearingClass]

///|
pub type EntryClassesMap = @ds.ConcurrentIDMap[@model.EntryClass]

///|
const GUIDANCE_CHECKSUM_CHUNK_SIZE : Int32 = 100

///|
priv enum GuidanceEvent {
  Intersection(Int32, Byte, Byte)
  Incoming
  LaneDescription(Array[UInt16])
  LaneTuple(@model.LaneTupleIdPair)
  Classes(@model.EntryClass, @model.BearingClass)
  Allowed(Bool)
  Turn(@model.TurnData, Int32)
}

///|
priv struct GuidanceScan {
  lanes : TurnLaneHandler
  detector : @intersection.MergableRoadDetector
  way_restrictions : @restriction_graph.WayRestrictionMap
}

///|
// Keep the first road for an edge. The intersection view can contain a repeated
// U-turn edge, and find_eid historically selected that first occurrence.
fn first_road_indices(
  roads : ArrayView[@model.ConnectedRoad],
) -> Map[@base.EdgeID, Int32] {
  let indices : Map[@base.EdgeID, Int32] = Map([])
  for index, road in roads {
    if indices.get(road.eid) is None {
      indices[road.eid] = index
    }
  }
  indices
}

///|
fn GuidanceScan::run(
  self : GuidanceScan,
  first : Int32,
  end : Int32,
  emit : (GuidanceEvent) -> Unit,
) -> Unit raise @base.Exception {
  let lanes = self.lanes
  let graph = lanes.node_based_graph
  for index in first..<end {
    let node = index.reinterpret_as_uint()
    let incoming = @intersection.get_incoming_edges(graph, node)
    let outgoing = @intersection.get_outgoing_edges(graph, node)
    let (geometries, merged) = @intersection.get_intersection_geometries(
      graph,
      lanes.compressed_geometries,
      lanes.node_coordinates[:],
      self.detector,
      node,
    )
    emit(
      Intersection(
        index,
        incoming.length().to_byte(),
        outgoing.length().to_byte(),
      ),
    )
    for edge in incoming {
      emit(Incoming)
      let view = @intersection.convert_to_intersection_view(
        graph,
        lanes.node_data_container,
        lanes.node_restriction_map,
        lanes.obstacle_nodes,
        geometries[:],
        lanes.turn_lanes_data,
        edge,
        outgoing[:],
        merged[:],
      )
      let roads = lanes.turn_analysis.assign_turn_types(
        edge.node,
        edge.edge,
        view[:],
      )
      let roads = lanes.assign_turn_lanes(edge.node, edge.edge, roads)
      let road_indices = first_road_indices(roads[:])
      // The U-turn bearing is invariant for every exit of this incoming edge.
      let uturn_bearing = @model.get_uturn_road(roads[:]).perceived_bearing
      let (entry, bearing) = classify_intersection(
        roads,
        lanes.node_coordinates[index],
      )
      emit(Classes(entry, bearing))
      let duplicated_nodes = self.way_restrictions.duplicated_node_ids(
        edge.node,
        node,
      )
      for exit in outgoing {
        // convert_to_intersection_view already performed this exact permission
        // check for every road it retained. Keep the full check for exits that
        // were omitted, such as a merged disallowed U-turn.
        let (allowed, turn_index) = match road_indices.get(exit.edge) {
          Some(index) => (roads[index].entry_allowed, Some(index))
          None =>
            (
              @intersection.is_turn_allowed(
                graph,
                lanes.node_data_container,
                lanes.node_restriction_map,
                lanes.obstacle_nodes,
                geometries[:],
                lanes.turn_lanes_data,
                edge,
                exit,
              ),
              None,
            )
        }
        emit(Allowed(allowed))
        if !allowed {
          continue
        }
        guard turn_index is Some(turn_index) else {
          raise @base.exception("allowed turn is missing from the intersection")
        }
        let turn = roads[turn_index]
        let data : @model.TurnData = {
          turn_instruction: turn.instruction,
          lane_data_id: turn.lane_data_id,
          entry_class_id: 0,
          pre_turn_bearing: @model.TurnBearing::TurnBearing(value=uturn_bearing),
          post_turn_bearing: @model.TurnBearing::TurnBearing(
            value=turn.perceived_bearing,
          ),
        }
        let destination = @model.get_target(graph, exit.edge)
        let mut delayed_count = 0
        for duplicated_node in duplicated_nodes {
          if self.way_restrictions.is_restricted(duplicated_node, destination) {
            let restrictions = self.way_restrictions.get_restrictions(
              duplicated_node, destination,
            )
            if restrictions.any(restriction => restriction.is_unconditional()) {
              continue
            }
          }
          delayed_count += 1
        }
        emit(Turn(data, delayed_count))
      }
    }
  }
}

///|
priv struct GuidanceResults {
  bearing_ids : BearingClassesVector
  bearings : BearingClassesMap
  entries : EntryClassesMap
  turns : @model.TurnDataExternalContainer
  delayed : Array[@model.TurnData]
  progress : @base.Percent
  checksum : Ref[UInt32]
  intern_description : (Array[UInt16]) -> @base.LaneDescriptionID
  intern_lane : (@model.LaneTupleIdPair) -> @base.LaneDataID
}

///|
fn GuidanceResults::append_chunk(
  self : GuidanceResults,
  node_count : Int32,
  replay : ((GuidanceEvent) -> Unit) -> Unit raise @base.Exception,
) -> Unit raise @base.Exception {
  let checksum = @ds.ConnectivityChecksum::new()
  let ordinary : Array[@model.TurnData] = []
  let lane_ids : Array[@base.LaneDataID] = []
  let mut description_id = None
  let mut node = 0
  let mut entry_class_id : UInt16 = 0
  replay(event => {
    match event {
      Intersection(index, incoming, outgoing) => {
        node = index
        checksum.process_byte(incoming)
        checksum.process_byte(outgoing)
      }
      Incoming => {
        lane_ids.clear()
        description_id = None
      }
      LaneDescription(masks) =>
        description_id = Some((self.intern_description)(masks))
      LaneTuple(tuple) =>
        lane_ids.push(
          (self.intern_lane)({
            ..tuple,
            second: description_id.unwrap_or(tuple.second),
          }),
        )
      Classes(entry, bearing) => {
        entry_class_id = self.entries.concurrent_find_or_add(entry).to_uint16()
        self.bearing_ids[node] = self.bearings.concurrent_find_or_add(bearing)
      }
      Allowed(value) => checksum.process_bit(value)
      Turn(data, delayed_count) => {
        let lane_data_id = if lane_ids.is_empty() ||
          data.lane_data_id == @base.INVALID_LANE_DATAID {
          data.lane_data_id
        } else {
          lane_ids[data.lane_data_id.to_int()]
        }
        let data = { ..data, lane_data_id, entry_class_id, }
        ordinary.push(data)
        for _ in 0..<delayed_count {
          self.delayed.push(data)
        }
      }
    }
  })
  self.progress.print_addition(node_count.reinterpret_as_uint())
  self.checksum.val = checksum.update_checksum(self.checksum.val)
  self.turns.append(ordinary[:])
}

///|
/// Appends guidance in edge expansion order and computes the matching connectivity checksum.
pub fn annotate_turns(
  node_based_graph : @model.NodeBasedDynamicGraph,
  edge_based_node_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_edge_container : @model.CompressedEdgeContainer,
  obstacle_nodes : @osm_ext.ObstacleMap,
  node_restriction_map : @restriction_graph.RestrictionMap,
  way_restriction_map : @restriction_graph.WayRestrictionMap,
  string_table : @model.StringTable,
  suffix_table : @model.SuffixTable,
  turn_lanes_data : @model.TurnLanesIndexedArray,
  lane_description_map : @model.LaneDescriptionMap,
  lane_data_map : @model.LaneDataIdMap,
  turn_data_container : @model.TurnDataExternalContainer,
  bearing_class_by_node_based_node : BearingClassesVector,
  bearing_class_hash : BearingClassesMap,
  entry_class_hash : EntryClassesMap,
  connectivity_checksum : Ref[UInt32],
  workers~ : Int32 = 1,
) -> Unit raise @base.Exception {
  @base.Log::new(LogInfo).write("Generating guidance turns ").flush()
  let detector = @intersection.MergableRoadDetector::new(
    node_based_graph, edge_based_node_container, node_coordinates, compressed_edge_container,
    node_restriction_map, obstacle_nodes, turn_lanes_data, string_table, suffix_table,
  )
  let turn_analysis = TurnAnalysis::new(
    node_based_graph, edge_based_node_container, node_coordinates, compressed_edge_container,
    node_restriction_map, obstacle_nodes, turn_lanes_data, string_table, suffix_table,
  )
  defer turn_analysis.close()
  let lanes = TurnLaneHandler::new(
    node_based_graph, edge_based_node_container, node_coordinates, compressed_edge_container,
    node_restriction_map, obstacle_nodes, turn_lanes_data, lane_description_map,
    turn_analysis, lane_data_map,
  )
  defer lanes.close()
  let node_count = @model.get_number_of_nodes(node_based_graph)
  bearing_class_by_node_based_node.resize(node_count, 0xffff_ffffU)
  connectivity_checksum.val = 0U
  let progress_log = @base.UnbufferedLog::new(LogInfo)
  let results : GuidanceResults = {
    bearing_ids: bearing_class_by_node_based_node,
    bearings: bearing_class_hash,
    entries: entry_class_hash,
    turns: turn_data_container,
    delayed: [],
    progress: @base.Percent::new(
      progress_log.log,
      node_count.reinterpret_as_uint(),
    ),
    checksum: connectivity_checksum,
    intern_description: lanes.intern_description,
    intern_lane: lanes.intern_lane,
  }
  let scan : GuidanceScan = {
    lanes,
    detector,
    way_restrictions: way_restriction_map,
  }
  if workers > 1 && node_count > GUIDANCE_CHECKSUM_CHUNK_SIZE {
    annotate_guidance_parallel(scan, results, node_count, workers)
  } else {
    for first = 0; first < node_count; {
      let end = first + (node_count - first).min(GUIDANCE_CHECKSUM_CHUNK_SIZE)
      results.append_chunk(end - first, emit => scan.run(first, end, emit))
      continue end
    }
  }
  if node_count != 0 {
    progress_log.flush()
  }

  // Delayed turns have the same indices as the delayed edge-expanded edges.
  turn_data_container.append(results.delayed[:])
  @base.Log::new(LogInfo).write("done.").flush()
  @base.Log::new(LogInfo)
  .write(
    "Created \{entry_class_hash.data.length()} entry classes and \{bearing_class_hash.data.length()} Bearing Classes",
  )
  .flush()
}
