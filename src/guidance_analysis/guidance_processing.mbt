// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/guidance_processing.hpp, src/guidance/guidance_processing.cpp

///|
pub type BearingClassesVector = Array[@base.BearingClassID]

///|
pub type BearingClassesMap = @ds.ConcurrentIDMap[@model.BearingClass]

///|
pub type EntryClassesMap = @ds.ConcurrentIDMap[@model.EntryClass]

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
) -> Unit raise @base.Exception {
  @base.Log::new(LogInfo).write("Generating guidance turns ").flush()
  let mergable_road_detector = @intersection.MergableRoadDetector::new(
    node_based_graph, edge_based_node_container, node_coordinates, compressed_edge_container,
    node_restriction_map, obstacle_nodes, turn_lanes_data, string_table, suffix_table,
  )
  let turn_analysis = TurnAnalysis::new(
    node_based_graph, edge_based_node_container, node_coordinates, compressed_edge_container,
    node_restriction_map, obstacle_nodes, turn_lanes_data, string_table, suffix_table,
  )
  defer turn_analysis.close()
  let turn_lane_handler = TurnLaneHandler::new(
    node_based_graph, edge_based_node_container, node_coordinates, compressed_edge_container,
    node_restriction_map, obstacle_nodes, turn_lanes_data, lane_description_map,
    turn_analysis, lane_data_map,
  )
  defer turn_lane_handler.close()

  let node_count = @model.get_number_of_nodes(node_based_graph)
  bearing_class_by_node_based_node.resize(node_count, 0xffff_ffffU)
  connectivity_checksum.val = 0U
  let progress_log = @base.UnbufferedLog::new(LogInfo)
  let progress = @base.Percent::new(
    progress_log.log,
    node_count.reinterpret_as_uint(),
  )
  let continuous_turn_data : Array[@model.TurnData] = []
  let delayed_turn_data : Array[@model.TurnData] = []

  // Match the connectivity checksum chunks used during edge expansion.
  for first = 0; first < node_count; {
    let end = first + (node_count - first).min(100)
    let checksum = @ds.ConnectivityChecksum::new()
    for index in first..<end {
      let intersection_node = index.reinterpret_as_uint()
      let incoming_edges = @intersection.get_incoming_edges(
        node_based_graph, intersection_node,
      )
      let outgoing_edges = @intersection.get_outgoing_edges(
        node_based_graph, intersection_node,
      )
      let (edge_geometries, merged_edge_ids) = @intersection.get_intersection_geometries(
        node_based_graph,
        compressed_edge_container,
        node_coordinates[:],
        mergable_road_detector,
        intersection_node,
      )
      checksum.process_byte(incoming_edges.length().to_byte())
      checksum.process_byte(outgoing_edges.length().to_byte())

      for incoming_edge in incoming_edges {
        let view = @intersection.convert_to_intersection_view(
          node_based_graph,
          edge_based_node_container,
          node_restriction_map,
          obstacle_nodes,
          edge_geometries[:],
          turn_lanes_data,
          incoming_edge,
          outgoing_edges[:],
          merged_edge_ids[:],
        )
        let roads = turn_analysis.assign_turn_types(
          incoming_edge.node,
          incoming_edge.edge,
          view[:],
        )
        let roads = turn_lane_handler.assign_turn_lanes(
          incoming_edge.node,
          incoming_edge.edge,
          roads,
        )
        let (entry_class, bearing_class) = classify_intersection(
          roads,
          node_coordinates[index],
        )
        let entry_class_id = entry_class_hash
          .concurrent_find_or_add(entry_class)
          .to_uint16()
        bearing_class_by_node_based_node[index] = bearing_class_hash.concurrent_find_or_add(
          bearing_class,
        )
        let duplicated_nodes = way_restriction_map.duplicated_node_ids(
          incoming_edge.node,
          intersection_node,
        )

        for outgoing_edge in outgoing_edges {
          let allowed = @intersection.is_turn_allowed(
            node_based_graph,
            edge_based_node_container,
            node_restriction_map,
            obstacle_nodes,
            edge_geometries[:],
            turn_lanes_data,
            incoming_edge,
            outgoing_edge,
          )
          checksum.process_bit(allowed)
          if !allowed {
            continue
          }
          let turn_index = match @model.find_eid(roads[:], outgoing_edge.edge) {
            Some(turn_index) => turn_index
            None =>
              raise @base.exception(
                "allowed turn is missing from the intersection",
              )
          }
          let turn = roads[turn_index]
          let data : @model.TurnData = {
            turn_instruction: turn.instruction,
            lane_data_id: turn.lane_data_id,
            entry_class_id,
            pre_turn_bearing: @model.TurnBearing::TurnBearing(
              value=@model.get_uturn_road(roads[:]).perceived_bearing,
            ),
            post_turn_bearing: @model.TurnBearing::TurnBearing(
              value=turn.perceived_bearing,
            ),
          }
          continuous_turn_data.push(data)

          let destination = @model.get_target(
            node_based_graph,
            outgoing_edge.edge,
          )
          for duplicated_node in duplicated_nodes {
            if way_restriction_map.is_restricted(duplicated_node, destination) {
              let restrictions = way_restriction_map.get_restrictions(
                duplicated_node, destination,
              )
              if restrictions.any(restriction => restriction.is_unconditional()) {
                continue
              }
            }
            delayed_turn_data.push(data)
          }
        }
      }
    }

    progress.print_addition((end - first).reinterpret_as_uint())
    connectivity_checksum.val = checksum.update_checksum(
      connectivity_checksum.val,
    )
    turn_data_container.append(continuous_turn_data[:])
    continuous_turn_data.clear()
    continue end
  }
  if node_count != 0 {
    progress_log.flush()
  }

  // Delayed turns have the same indices as the delayed edge-expanded edges.
  turn_data_container.append(delayed_turn_data[:])
  @base.Log::new(LogInfo).write("done.").flush()
  @base.Log::new(LogInfo)
  .write(
    "Created \{entry_class_hash.data.length()} entry classes and \{bearing_class_hash.data.length()} Bearing Classes",
  )
  .flush()
}
