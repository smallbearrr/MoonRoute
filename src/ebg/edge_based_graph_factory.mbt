// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/edge_based_graph_factory.hpp, src/extractor/edge_based_graph_factory.cpp

///|
/// Identifies a turn by the three adjacent uncompressed nodes.
pub(all) struct TurnIndexBlock {
  from_id : @base.NodeID
  via_id : @base.NodeID
  to_id : @base.NodeID
}

///|
pub impl @io.Bytewise for TurnIndexBlock with fn byte_width() {
  12
}

///|
pub impl @io.Bytewise for TurnIndexBlock with fn to_bytes(value) {
  let writer = @io.BufferWriter::new()
  writer.write_from(value.from_id)
  writer.write_from(value.via_id)
  writer.write_from(value.to_id)
  writer.get_buffer()
}

///|
pub impl @io.Bytewise for TurnIndexBlock with fn encode(
  value,
  target,
  expected_width,
) {
  if expected_width is Some(width) && width != 12 {
    raise @base.exception("invalid serialized width")
  }
  target.write_uint_le(value.from_id)
  target.write_uint_le(value.via_id)
  target.write_uint_le(value.to_id)
}

///|
pub impl @io.Bytewise for TurnIndexBlock with fn from_bytes(bytes) {
  if bytes.length() != 12 {
    raise @base.exception("invalid turn index block width")
  }
  let from_id = bytes.unsafe_read_uint32_le(0)
  let via_id = bytes.unsafe_read_uint32_le(4)
  let to_id = bytes.unsafe_read_uint32_le(8)
  { from_id, via_id, to_id, }
}

///|
pub struct EdgeBasedGraphFactory {
  priv node_based_graph : @model.NodeBasedDynamicGraph
  priv node_data_container : @model.EdgeBasedNodeDataContainer
  priv compressed_edges : @model.CompressedEdgeContainer
  priv coordinates : Array[@geo.Coordinate]
  priv string_table : @model.StringTable
  priv segregated_edges : @hashset.HashSet[@base.EdgeID]
  priv lane_description_map : @model.LaneDescriptionMap
  priv edge_list : @ds.DeallocatingVector[@model.EdgeBasedEdge]
  priv mut node_segments : Array[@model.EdgeBasedNodeSegment]
  priv mut node_weights : Array[@base.EdgeWeight]
  priv mut node_durations : Array[@base.EdgeDuration]
  priv mut node_distances : Array[@base.EdgeDistance]
  priv mut connectivity_checksum : UInt32
  priv mut number_of_nodes : UInt64
  priv mut nbe_to_ebn : FixedArray[@base.NodeID]
}

///|
pub fn EdgeBasedGraphFactory::new(
  node_based_graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  compressed_edge_container : @model.CompressedEdgeContainer,
  coordinates : Array[@geo.Coordinate],
  string_table : @model.StringTable,
  segregated_edges : @hashset.HashSet[@base.EdgeID],
  lane_description_map : @model.LaneDescriptionMap,
) -> EdgeBasedGraphFactory {
  {
    node_based_graph,
    node_data_container,
    compressed_edges: compressed_edge_container,
    coordinates,
    string_table,
    segregated_edges,
    lane_description_map,
    edge_list: @ds.DeallocatingVector::new_with_element_size(24),
    node_segments: [],
    node_weights: [],
    node_durations: [],
    node_distances: [],
    connectivity_checksum: 0,
    number_of_nodes: 0,
    nbe_to_ebn: FixedArray::make(0, @base.SPECIAL_NODEID),
  }
}

///|
/// Transfers the generated edges into an empty output vector.
pub fn EdgeBasedGraphFactory::get_edge_based_edges(
  self : EdgeBasedGraphFactory,
  output : @ds.DeallocatingVector[@model.EdgeBasedEdge],
) -> Unit raise @base.Exception {
  if output.size() != 0 {
    raise @base.exception("Vector is not empty")
  }
  self.edge_list.swap(output)
}

///|
/// Exchanges the factory's segments with the caller's array.
pub fn EdgeBasedGraphFactory::get_edge_based_node_segments(
  self : EdgeBasedGraphFactory,
  output : Ref[Array[@model.EdgeBasedNodeSegment]],
) -> Unit {
  let segments = self.node_segments
  self.node_segments = output.val
  output.val = segments
}

///|
/// Exchanges the factory's weights with the caller's array.
pub fn EdgeBasedGraphFactory::get_edge_based_node_weights(
  self : EdgeBasedGraphFactory,
  output : Ref[Array[@base.EdgeWeight]],
) -> Unit {
  let weights = self.node_weights
  self.node_weights = output.val
  output.val = weights
}

///|
/// Exchanges the factory's durations with the caller's array.
pub fn EdgeBasedGraphFactory::get_edge_based_node_durations(
  self : EdgeBasedGraphFactory,
  output : Ref[Array[@base.EdgeDuration]],
) -> Unit {
  let durations = self.node_durations
  self.node_durations = output.val
  output.val = durations
}

///|
/// Exchanges the factory's distances with the caller's array.
pub fn EdgeBasedGraphFactory::get_edge_based_node_distances(
  self : EdgeBasedGraphFactory,
  output : Ref[Array[@base.EdgeDistance]],
) -> Unit {
  let distances = self.node_distances
  self.node_distances = output.val
  output.val = distances
}

///|
pub fn EdgeBasedGraphFactory::get_connectivity_checksum(
  self : EdgeBasedGraphFactory,
) -> UInt32 {
  self.connectivity_checksum
}

///|
pub fn EdgeBasedGraphFactory::get_number_of_edge_based_nodes(
  self : EdgeBasedGraphFactory,
) -> UInt64 {
  self.number_of_nodes
}

///|
pub fn EdgeBasedGraphFactory::run(
  self : EdgeBasedGraphFactory,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  turn_weight_penalties_filename : String,
  turn_duration_penalties_filename : String,
  turn_penalties_index_filename : String,
  cnbg_ebg_mapping_path : String,
  conditional_penalties_filename : String,
  maneuver_overrides_filename : String,
  node_restriction_map : @restriction_graph.RestrictionMap,
  conditional_restriction_map : @restriction_graph.ConditionalRestrictionMap,
  way_restriction_map : @restriction_graph.WayRestrictionMap,
  maneuver_overrides : ArrayView[@model.UnresolvedManeuverOverride],
  workers~ : UInt32 = 1,
) -> Unit raise {
  self.edge_list.clear()
  self.node_segments = []
  self.node_weights = []
  self.node_durations = []
  self.node_distances = []
  self.connectivity_checksum = 0

  let renumber = @bench.monotonic_clock_start()
  let ordinary_nodes = self.label_edge_based_nodes()
  let node_count = ordinary_nodes +
    way_restriction_map.number_of_duplicated_nodes()
  self.number_of_nodes = node_count.to_uint64()
  let renumber = @bench.monotonic_clock_end(renumber) / 1_000_000.0

  self.node_data_container.resize_nodes(node_count)
  let generate_nodes = @bench.monotonic_clock_start()
  let mapping = self.generate_edge_expanded_nodes(
    way_restriction_map, ordinary_nodes,
  )
  @model.write_nbg_mapping(cnbg_ebg_mapping_path, mapping[:])
  let generate_nodes = @bench.monotonic_clock_end(generate_nodes) / 1_000_000.0

  let generate_edges = @bench.monotonic_clock_start()
  let node_based_edge_count = self.generate_edge_expanded_edges(
    scripting_environment, node_restriction_map, conditional_restriction_map, way_restriction_map,
    maneuver_overrides, turn_weight_penalties_filename, turn_duration_penalties_filename,
    turn_penalties_index_filename, conditional_penalties_filename, maneuver_overrides_filename,
    workers,
  )
  let generate_edges = @bench.monotonic_clock_end(generate_edges) / 1_000_000.0

  @base.Log::new(LogInfo)
  .write("Generated \{self.node_segments.length()} edge based node segments")
  .flush()
  @base.Log::new(LogInfo)
  .write("Node-based graph contains \{node_based_edge_count} edges")
  .flush()
  @base.Log::new(LogInfo)
  .write("Edge-expanded graph contains \{self.edge_list.size()} edges")
  .flush()
  @base.Log::new(LogInfo)
  .write("Timing statistics for edge-expanded graph:")
  .flush()
  @base.Log::new(LogInfo).write("Renumbering edges: \{renumber}s").flush()
  @base.Log::new(LogInfo).write("Generating nodes: \{generate_nodes}s").flush()
  @base.Log::new(LogInfo).write("Generating edges: \{generate_edges}s").flush()
}

///|
fn EdgeBasedGraphFactory::label_edge_based_nodes(
  self : EdgeBasedGraphFactory,
) -> Int32 {
  let graph = self.node_based_graph
  self.nbe_to_ebn = FixedArray::make(
    @model.get_edge_capacity(graph),
    @base.SPECIAL_NODEID,
  )
  for node in 0..<@model.get_number_of_nodes(graph) {
    let node = node.reinterpret_as_uint()
    for edge in @model.begin_edges(graph, node)..<@model.end_edges(graph, node) {
      let data = @model.get_edge_data(graph, edge.reinterpret_as_uint())
      if data.reversed {
        continue
      }
      self.nbe_to_ebn[edge] = self.node_weights.length().reinterpret_as_uint()
      self.node_weights.push(data.weight)
      self.node_durations.push(data.duration)
      self.node_distances.push(data.distance)
    }
  }
  self.node_weights.length()
}

///|
fn segment_id(node : @base.NodeID) -> @base.SegmentID {
  if node == @base.SPECIAL_NODEID {
    @base.SegmentID::new(@base.SPECIAL_SEGMENTID, false)
  } else {
    @base.SegmentID::new(node, true)
  }
}

///|
fn EdgeBasedGraphFactory::append_segments(
  self : EdgeBasedGraphFactory,
  mapping : @model.NBGToEBG,
  forward_geometry : ArrayView[@model.OnewayCompressedEdge],
  reverse_geometry : ArrayView[@model.OnewayCompressedEdge]?,
  startpoint : Bool,
) -> Unit raise @base.Exception {
  let forward_segment = segment_id(mapping.forward_ebg_node)
  let reverse_segment = segment_id(mapping.backward_ebg_node)
  let count = forward_geometry.length()
  let mut source = mapping.u
  for index in 0..<count {
    if reverse_geometry is Some(reverse) &&
      source != reverse[count - 1 - index].node_id {
      raise @base.exception("forward and reverse edge geometries do not match")
    }
    let target = forward_geometry[index].node_id
    // A repeated coordinate represents a penalty in the compressed geometry.
    if target != source {
      self.node_segments.push(
        @model.EdgeBasedNodeSegment::with_values(
          forward_segment,
          reverse_segment,
          source,
          target,
          index.to_uint16(),
          startpoint,
        ),
      )
      source = target
    }
  }
  if source != mapping.v {
    raise @base.exception("edge geometry does not reach its target node")
  }
}

///|
fn EdgeBasedGraphFactory::set_node_metadata(
  self : EdgeBasedGraphFactory,
  node : @base.NodeID,
  edge : @base.EdgeID,
  data : @model.NodeBasedEdgeData,
) -> Unit {
  self.node_data_container.set_node_metadata(
    node.reinterpret_as_int(),
    data.geometry_id,
    data.annotation_data,
    self.segregated_edges.contains(edge),
  )
}

///|
fn EdgeBasedGraphFactory::insert_edge_based_node(
  self : EdgeBasedGraphFactory,
  u : @base.NodeID,
  v : @base.NodeID,
) -> @model.NBGToEBG raise @base.Exception {
  let graph = self.node_based_graph
  let forward = @model.find_edge(graph, u, v)
  let reverse = @model.find_edge(graph, v, u)
  if forward == @base.SPECIAL_EDGEID || reverse == @base.SPECIAL_EDGEID {
    raise @base.exception("edge expansion requires paired node-based edges")
  }
  let forward_node = self.nbe_to_ebn[forward.reinterpret_as_int()]
  let reverse_node = self.nbe_to_ebn[reverse.reinterpret_as_int()]
  if forward_node == @base.SPECIAL_NODEID {
    raise @base.exception("edge expansion requires a traversable direction")
  }
  if reverse_node == @base.SPECIAL_NODEID {
    // Contraction treats a set sign bit as a one-way street.
    let weight = self.node_weights[forward_node.reinterpret_as_int()].value()
    self.node_weights[forward_node.reinterpret_as_int()] = @base.to_alias(
      weight | 0x80000000,
    )
  }
  let forward_geometry = self.compressed_edges.get_bucket_reference(forward)
  let reverse_geometry = self.compressed_edges.get_bucket_reference(reverse)
  if forward_geometry.is_empty() ||
    forward_geometry.length() != reverse_geometry.length() {
    raise @base.exception("invalid paired edge geometry")
  }
  let forward_data = @model.get_edge_data(graph, forward)
  let reverse_data = @model.get_edge_data(graph, reverse)
  self.set_node_metadata(forward_node, forward, forward_data)
  if reverse_node != @base.SPECIAL_NODEID {
    self.set_node_metadata(reverse_node, reverse, reverse_data)
  }
  let mapping : @model.NBGToEBG = {
    u,
    v,
    forward_ebg_node: forward_node,
    backward_ebg_node: reverse_node,
  }
  self.append_segments(
    mapping,
    forward_geometry[:],
    Some(reverse_geometry[:]),
    forward_data.flags.startpoint || reverse_data.flags.startpoint,
  )
  mapping
}

///|
fn EdgeBasedGraphFactory::generate_edge_expanded_nodes(
  self : EdgeBasedGraphFactory,
  way_restriction_map : @restriction_graph.WayRestrictionMap,
  ordinary_nodes : Int32,
) -> Array[@model.NBGToEBG] raise @base.Exception {
  let graph = self.node_based_graph
  let mapping : Array[@model.NBGToEBG] = []
  @base.Log::new(LogInfo).write("Generating edge expanded nodes ... ").flush()
  let node_count = @model.get_number_of_nodes(graph)
  let node_progress_log = @base.UnbufferedLog::new(LogInfo)
  let progress = @base.Percent::new(
    node_progress_log.log,
    node_count.reinterpret_as_uint(),
    is_terminal=@sys.stdout_isatty,
  )
  for u in 0..<node_count {
    let u = u.reinterpret_as_uint()
    progress.print_status(u)
    for edge in @model.begin_edges(graph, u)..<@model.end_edges(graph, u) {
      let v = @model.get_target(graph, edge.reinterpret_as_uint())
      if u >= v {
        continue
      }
      if self.nbe_to_ebn[edge] == @base.SPECIAL_NODEID {
        mapping.push(self.insert_edge_based_node(v, u))
      } else {
        mapping.push(self.insert_edge_based_node(u, v))
      }
    }
  }
  if node_count != 0 {
    node_progress_log.flush()
  }

  @base.Log::new(LogInfo)
  .write("Expanding via-way turn restrictions ... ")
  .flush()
  let via_edges = way_restriction_map.duplicated_via_edges()
  let via_progress_log = @base.UnbufferedLog::new(LogInfo)
  let progress = @base.Percent::new(
    via_progress_log.log,
    via_edges.length().reinterpret_as_uint(),
    is_terminal=@sys.stdout_isatty,
  )
  for index, via in via_edges {
    let id = (ordinary_nodes + index).reinterpret_as_uint()
    let edge = @model.find_edge(graph, via.from, via.to)
    if edge == @base.SPECIAL_EDGEID {
      raise @base.exception("restriction via edge is missing")
    }
    let original_id = self.nbe_to_ebn[edge.reinterpret_as_int()]
    if original_id == @base.SPECIAL_NODEID {
      raise @base.exception("restriction via edge is reversed")
    }
    let data = @model.get_edge_data(graph, edge)
    self.set_node_metadata(id, edge, data)
    let original_index = original_id.reinterpret_as_int()
    self.node_weights.push(self.node_weights[original_index])
    self.node_durations.push(self.node_durations[original_index])
    self.node_distances.push(self.node_distances[original_index])

    // Duplicate nodes must be represented in both partitioning and snapping.
    let entry : @model.NBGToEBG = {
      u: via.from,
      v: via.to,
      forward_ebg_node: id,
      backward_ebg_node: @base.SPECIAL_NODEID,
    }
    mapping.push(entry)
    let geometry = self.compressed_edges.get_bucket_reference(edge)
    self.append_segments(entry, geometry[:], None, data.flags.startpoint)
    progress.print_status(index.reinterpret_as_uint())
  }
  if !via_edges.is_empty() {
    via_progress_log.flush()
  }
  @base.Log::new(LogInfo)
  .write(
    "Generated \{self.number_of_nodes} nodes (\{via_edges.length()} of which are duplicates) and \{self.node_segments.length()} segments in edge-expanded graph",
  )
  .flush()
  mapping
}

///|
priv struct EdgeWithTurnData {
  edge : @model.EdgeBasedEdge
  index : TurnIndexBlock
  weight : @base.TurnPenalty
  duration : @base.TurnPenalty
}

///|
priv type EmitExpandedTurn = (EdgeWithTurnData, UInt32, UInt32, Bool) -> Unit raise

///|
priv struct TurnLocation {
  incoming : @model.IntersectionEdge
  outgoing : @model.IntersectionEdge
  destination : @base.NodeID
  angle : Double
  is_uturn : Bool
  source_road : @profile_api.ExtractionTurnLeg
  target_road : @profile_api.ExtractionTurnLeg
  roads_on_right : Array[@profile_api.ExtractionTurnLeg]
  roads_on_left : Array[@profile_api.ExtractionTurnLeg]
}

///|
fn connected_road_info(
  graph : @model.NodeBasedDynamicGraph,
  intersection : @base.NodeID,
  road : @model.IntersectionViewData,
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  reverse_edges : ArrayView[@base.EdgeID],
) -> @profile_api.ExtractionTurnLeg raise @base.Exception {
  let edge = @model.get_edge_data(graph, road.eid)
  let is_incoming = if edge.reversed {
    true
  } else {
    let reverse = if reverse_edges.length() == 0 {
      @model.find_edge(graph, @model.get_target(graph, road.eid), intersection)
    } else {
      let mut found_index = -1
      for index, outgoing in outgoing_edges {
        if outgoing.edge == road.eid && index < reverse_edges.length() {
          found_index = index
          break
        }
      }
      if found_index < 0 {
        @model.find_edge(
          graph,
          @model.get_target(graph, road.eid),
          intersection,
        )
      } else {
        reverse_edges[found_index]
      }
    }
    reverse != @base.SPECIAL_EDGEID &&
    !@model.get_edge_data(graph, reverse).reversed
  }
  let distance = @intersection.find_edge_length(geometries, road.eid)
  let classification = edge.flags.road_classification
  @profile_api.ExtractionTurnLeg::new(
    edge.flags.restricted,
    classification.is_motorway_class(),
    classification.is_link_class(),
    classification.get_number_of_lanes().to_int(),
    edge.flags.highway_turn_classification.to_int(),
    edge.flags.access_turn_classification.to_int(),
    (36.0 * distance / edge.duration.value().to_double()).to_int(),
    distance,
    classification.get_priority(),
    is_incoming,
    !edge.reversed,
  )
}

///|
fn EdgeBasedGraphFactory::describe_turn(
  self : EdgeBasedGraphFactory,
  incoming : @model.IntersectionEdge,
  outgoing : @model.IntersectionEdge,
  connected_roads : @model.IntersectionView,
  turn_position : Int32,
  roads_on_right : Array[@profile_api.ExtractionTurnLeg],
  roads_on_left : Array[@profile_api.ExtractionTurnLeg],
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  reverse_edges : ArrayView[@base.EdgeID],
  warn : (@base.NodeID, Bool) -> Unit,
) -> TurnLocation raise @base.Exception {
  let angle = connected_roads[turn_position].angle
  let is_uturn = @model.getTurnDirection(angle) == @model.UTurn
  let graph = self.node_based_graph
  roads_on_right.clear()
  roads_on_left.clear()
  for index in 1..<connected_roads.length() {
    if index == turn_position {
      continue
    }
    let road = connected_road_info(
      graph,
      outgoing.node,
      connected_roads[index],
      geometries,
      outgoing_edges,
      reverse_edges,
    )
    if is_uturn || index < turn_position {
      roads_on_right.push(road)
    } else {
      roads_on_left.push(road)
    }
  }
  if is_uturn != (turn_position == 0) {
    warn(outgoing.node, is_uturn)
  }
  {
    incoming,
    outgoing,
    destination: @model.get_target(graph, outgoing.edge),
    angle,
    is_uturn,
    source_road: connected_road_info(
      graph,
      outgoing.node,
      connected_roads[0],
      geometries,
      outgoing_edges,
      reverse_edges,
    ),
    target_road: connected_road_info(
      graph,
      outgoing.node,
      connected_roads[turn_position],
      geometries,
      outgoing_edges,
      reverse_edges,
    ),
    roads_on_right,
    roads_on_left,
  }
}

///|
fn EdgeBasedGraphFactory::log_uturn_warning(
  self : Self,
  node : @base.NodeID,
  is_uturn : Bool,
) -> Unit {
  let warning = if is_uturn {
    "Turn is a u turn but not turning to the first connected edge of the intersection."
  } else {
    "Turn is a u turn but not classified as a u turn."
  }
  let osm_link = @geo.to_osm_link(self.coordinates[node.reinterpret_as_int()])
  @base.Log::new(LogWarning)
  .write("\{warning} Node ID: \{node}, OSM link: \{osm_link}")
  .flush()
}

///|
fn turn_penalty(value : Double) -> @base.TurnPenalty raise @base.Exception {
  // Truncation toward zero admits fractional values immediately below -32768.
  if !(value > -32769.0 && value < 32768.0) {
    raise @base.exception("turn penalty is outside the signed 16-bit range")
  }
  @base.to_alias(Int16::from_int(value.to_int()))
}

///|
fn EdgeBasedGraphFactory::generate_edge(
  self : EdgeBasedGraphFactory,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  weight_multiplier : Double,
  from_id : @base.NodeID,
  to_id : @base.NodeID,
  turn : TurnLocation,
  geometries : ArrayView[@model.IntersectionEdgeGeometry],
  copy_roads : Bool,
) -> EdgeWithTurnData raise {
  let graph = self.node_based_graph
  let from = turn.incoming.node
  let via = turn.outgoing.node
  let source = @model.get_edge_data(graph, turn.incoming.edge)
  let target = @model.get_edge_data(graph, turn.outgoing.edge)
  let source_annotation = self.node_data_container.get_annotation(
    source.annotation_data,
  )
  let target_annotation = self.node_data_container.get_annotation(
    target.annotation_data,
  )
  let source_class = source.flags.road_classification
  let target_class = target.flags.road_classification
  let source_length = @intersection.find_edge_length(
    geometries,
    turn.incoming.edge,
  )
  let target_length = @intersection.find_edge_length(
    geometries,
    turn.outgoing.edge,
  )
  let obstacles = @profile_api.ScriptingEnvironment::state(
      scripting_environment,
    ).obstacle_map
  let extracted_turn : @profile_api.ExtractionTurn = {
    angle: 180.0 - turn.angle,
    number_of_roads: turn.roads_on_right.length() +
    turn.roads_on_left.length() +
    (if turn.is_uturn { 1 } else { 2 }),
    is_u_turn: turn.is_uturn,
    has_traffic_light: obstacles.any_for(from, via, type_filter=TrafficSignals),
    is_left_hand_driving: source_annotation.is_left_hand_driving,
    source_restricted: source.flags.restricted,
    source_mode: source_annotation.travel_mode,
    source_is_motorway: source_class.is_motorway_class(),
    source_is_link: source_class.is_link_class(),
    source_is_roundabout: source.flags.roundabout || source.flags.circular,
    source_number_of_lanes: source_class.get_number_of_lanes().to_int(),
    source_highway_turn_classification: source.flags.highway_turn_classification.to_int(),
    source_access_turn_classification: source.flags.access_turn_classification.to_int(),
    source_speed: (source_length / source.duration.value().to_double() * 36.0).to_int(),
    source_priority_class: source_class.get_priority(),
    target_restricted: target.flags.restricted,
    target_mode: target_annotation.travel_mode,
    target_is_motorway: target_class.is_motorway_class(),
    target_is_link: target_class.is_link_class(),
    target_is_roundabout: target.flags.roundabout || target.flags.circular,
    target_number_of_lanes: target_class.get_number_of_lanes().to_int(),
    target_highway_turn_classification: target.flags.highway_turn_classification.to_int(),
    target_access_turn_classification: target.flags.access_turn_classification.to_int(),
    target_speed: (target_length / target.duration.value().to_double() * 36.0).to_int(),
    target_priority_class: target_class.get_priority(),
    from,
    via,
    to: turn.destination,
    // Via-way duplicates invoke the callback again with independent road data.
    source_road: if copy_roads {
      { ..turn.source_road, }
    } else {
      turn.source_road
    },
    target_road: if copy_roads {
      { ..turn.target_road, }
    } else {
      turn.target_road
    },
    roads_on_the_right: if copy_roads {
      turn.roads_on_right.map(road => { ..road, })
    } else {
      turn.roads_on_right
    },
    roads_on_the_left: if copy_roads {
      turn.roads_on_left.map(road => { ..road, })
    } else {
      turn.roads_on_left
    },
    weight: 0.0,
    duration: 0.0,
  }
  scripting_environment.process_turn(extracted_turn)
  let weight = turn_penalty(extracted_turn.weight * weight_multiplier)
  let duration = turn_penalty(extracted_turn.duration * 10.0)
  let edge_duration = source.duration.value() + duration.value().to_int()
  // The stored edge duration is a signed 30-bit value.
  let edge = @model.EdgeBasedEdge::with_values(
    from_id,
    to_id,
    @base.SPECIAL_NODEID,
    source.weight + @base.to_alias(weight.value().to_int()),
    @base.to_alias(edge_duration << 2 >> 2),
    source.distance,
    true,
    false,
  )
  let index : TurnIndexBlock = {
    from_id: if self.compressed_edges.is_trivial(turn.incoming.edge) {
      from
    } else {
      self.compressed_edges.get_last_edge_source_id(turn.incoming.edge)
    },
    via_id: via,
    to_id: self.compressed_edges.get_first_edge_target_id(turn.outgoing.edge),
  }
  { edge, index, weight, duration, }
}

///|
priv struct ExpandedTurns {
  turn_weights : Array[@base.TurnPenalty]
  turn_durations : Array[@base.TurnPenalty]
  turn_indices : Array[TurnIndexBlock]
  delayed : Array[EdgeWithTurnData]
  conditionals : Map[
    (@base.NodeID, @base.NodeID),
    Array[@model.ConditionalTurnPenalty],
  ]
  maneuver_turns : Map[
    @model.NodeBasedTurn,
    Array[(@base.NodeID, @base.NodeID)],
  ]
}

///|
fn[T, K : Hash + Eq] append_to_group(
  groups : Map[K, Array[T]],
  key : K,
  value : T,
) -> Unit {
  match groups.get(key) {
    Some(group) => group.push(value)
    None => groups[key] = [value]
  }
}

///|
fn ExpandedTurns::add_conditional(
  self : ExpandedTurns,
  from : @base.NodeID,
  to : @base.NodeID,
  location : @geo.Coordinate,
  restriction : @model.TurnRestriction,
) -> Unit {
  let conditions = restriction.condition.map(hours => {
    ..hours,
    times: hours.times.copy(),
    weekdays: hours.weekdays.copy(),
    monthdays: hours.monthdays.copy(),
  })
  append_to_group(self.conditionals, (from, to), {
    turn_offset: 0xffffffffffffffffUL,
    location,
    conditions,
  })
}

///|
fn EdgeBasedGraphFactory::transfer_turn(
  self : EdgeBasedGraphFactory,
  turns : ExpandedTurns,
  data : EdgeWithTurnData,
) -> Unit {
  self.edge_list.push_back(data.edge)
  turns.turn_indices.push(data.index)
  turns.turn_weights.push(data.weight)
  turns.turn_durations.push(data.duration)
}

///|
fn ExpandedTurns::resolve_maneuver_overrides(
  self : ExpandedTurns,
  unresolved : ArrayView[@model.UnresolvedManeuverOverride],
) -> (Array[@model.StorageManeuverOverride], Array[@base.NodeID]) {
  let overrides = []
  let node_sequences = []
  for entry in unresolved {
    let turns = entry.turns()
    let mut paths = self.maneuver_turns
      .get(turns[0])
      .unwrap_or([])
      .map(pair => [pair.0, pair.1])
    for index in 1..<turns.length() {
      let candidates = self.maneuver_turns.get(turns[index]).unwrap_or([])
      let extended_paths = []
      for path in paths {
        let from = path[path.length() - 1]
        for pair in candidates {
          if pair.0 == from {
            path.push(pair.1)
            extended_paths.push(path)
            break
          }
        }
      }
      paths = extended_paths
    }
    for path in paths {
      let node_sequence_offset_begin = node_sequences
        .length()
        .reinterpret_as_uint()
      node_sequences.append(path)
      overrides.push(@model.StorageManeuverOverride::{
        node_sequence_offset_begin,
        node_sequence_offset_end: node_sequences.length().reinterpret_as_uint(),
        start_node: path[0],
        instruction_node: entry.instruction_node,
        override_type: entry.override_type,
        direction: entry.direction,
      })
    }
  }
  overrides.sort_by((a, b) => a.start_node.compare(b.start_node))
  (overrides, node_sequences)
}

///|
fn EdgeBasedGraphFactory::index_conditionals(
  self : EdgeBasedGraphFactory,
  turns : ExpandedTurns,
) -> Array[@model.ConditionalTurnPenalty] {
  let indexed = []
  for index in 0..<self.edge_list.size() {
    let edge = self.edge_list[index]
    edge.data.turn_id = index.reinterpret_as_uint()
    if turns.conditionals.get((edge.source, edge.target)) is Some(penalties) {
      for penalty in penalties {
        indexed.push({ ..penalty, turn_offset: edge.data.turn_id.to_uint64(), })
      }
    }
  }
  indexed
}

///|
priv struct TurnExpansion {
  scripting_environment : &@profile_api.ScriptingEnvironment
  node_restriction_map : @restriction_graph.RestrictionMap
  way_restriction_map : @restriction_graph.WayRestrictionMap
  obstacles : @osm_ext.ObstacleMap
  turn_lanes : @model.TurnLanesIndexedArray
  detector : @intersection.MergableRoadDetector
  weight_multiplier : Double
  ebn_count : UInt32
  duplicate_start : UInt32
}

///|
priv struct ExpansionRangeResult {
  byte_count : Int64
  incoming_edges : Int32
}

///|
priv struct ExpansionScratch {
  incoming_edges : Array[@model.IntersectionEdge]
  outgoing_edges : Array[@model.IntersectionEdge]
  reverse_edges : Array[@base.EdgeID]
  view_geometries : Array[@model.IntersectionEdgeGeometry]
  connected_positions : Array[Int32]
  roads_on_right : Array[@profile_api.ExtractionTurnLeg]
  roads_on_left : Array[@profile_api.ExtractionTurnLeg]
}

///|
fn ExpansionScratch::new() -> Self {
  {
    incoming_edges: [],
    outgoing_edges: [],
    reverse_edges: [],
    view_geometries: [],
    connected_positions: [],
    roads_on_right: [],
    roads_on_left: [],
  }
}

///|
fn fill_incoming_edges(
  graph : @model.NodeBasedDynamicGraph,
  intersection : @base.NodeID,
  result : Array[@model.IntersectionEdge],
) -> Unit {
  result.clear()
  for
    outgoing in graph.begin_edges(intersection)..<graph.end_edges(intersection) {
    let edge = outgoing.reinterpret_as_uint()
    let from = @model.get_target(graph, edge)
    let incoming = @model.find_edge(graph, from, intersection)
    if incoming != @base.SPECIAL_EDGEID &&
      !@model.get_edge_data(graph, incoming).reversed {
      result.push({ node: from, edge: incoming, })
    }
  }
  result.sort()
}

///|
fn fill_outgoing_edges(
  graph : @model.NodeBasedDynamicGraph,
  intersection : @base.NodeID,
  result : Array[@model.IntersectionEdge],
) -> Unit {
  result.clear()
  for
    outgoing in graph.begin_edges(intersection)..<graph.end_edges(intersection) {
    result.push({ node: intersection, edge: outgoing.reinterpret_as_uint(), })
  }
  result.sort()
}

///|
fn fill_view_geometries(
  graph : @model.NodeBasedDynamicGraph,
  intersection : @base.NodeID,
  geometries : Array[@model.IntersectionEdgeGeometry],
  outgoing_edges : ArrayView[@model.IntersectionEdge],
  reverse_edges : ArrayView[@base.EdgeID],
  result : Array[@model.IntersectionEdgeGeometry],
) -> Unit {
  // Build the same geometry list as get_connected_roads_for_edge_geometries.
  result.clear()
  result.append(geometries)
  for geometry in geometries {
    let mut reverse_edge = @base.SPECIAL_EDGEID
    let mut reverse_index = -1
    for index, outgoing in outgoing_edges {
      if outgoing.edge == geometry.eid && index < reverse_edges.length() {
        reverse_index = index
        break
      }
    }
    if reverse_index >= 0 {
      reverse_edge = reverse_edges[reverse_index]
    } else {
      reverse_edge = graph.find_edge(
        graph.get_target(geometry.eid),
        intersection,
      )
    }
    result.push({
      eid: reverse_edge,
      initial_bearing: @geo.reverse(geometry.initial_bearing),
      perceived_bearing: @geo.reverse(geometry.perceived_bearing),
      segment_length: geometry.segment_length,
    })
  }
  result.sort_by(compare_geometry_eid)
}

///|
fn compare_geometry_eid(
  lhs : @model.IntersectionEdgeGeometry,
  rhs : @model.IntersectionEdgeGeometry,
) -> Int32 {
  lhs.eid.compare(rhs.eid)
}

///|
fn EdgeBasedGraphFactory::expand_turn_range(
  self : Self,
  expansion : TurnExpansion,
  first : Int32,
  end : Int32,
  scratch : ExpansionScratch,
  checksum : @ds.ConnectivityChecksum,
  immutable_turn_inputs : Bool,
  emit : EmitExpandedTurn,
  warn : (@base.NodeID, Bool) -> Unit,
) -> ExpansionRangeResult raise {
  let graph = self.node_based_graph
  let {
    incoming_edges,
    outgoing_edges,
    reverse_edges,
    view_geometries,
    connected_positions,
    roads_on_right,
    roads_on_left,
  } = scratch
  let coordinates = self.coordinates[:]
  let has_duplicates = expansion.duplicate_start != expansion.ebn_count
  let no_duplicates : Array[UInt64] = []
  let mut node_based_edge_count = 0
  let mut checksum_bytes = 0L
  for index in first..<end {
    let intersection = index.reinterpret_as_uint()
    fill_incoming_edges(graph, intersection, incoming_edges)
    fill_outgoing_edges(graph, intersection, outgoing_edges)
    reverse_edges.clear()
    if immutable_turn_inputs {
      for outgoing in outgoing_edges {
        let target = graph.get_target(outgoing.edge)
        reverse_edges.push(graph.find_edge(target, intersection))
      }
    }
    let (geometries, merged) = @intersection.get_intersection_geometries(
      graph,
      self.compressed_edges,
      coordinates,
      expansion.detector,
      intersection,
    )
    let geometry_view = geometries[:]
    checksum.process_byte(incoming_edges.length().to_byte())
    checksum.process_byte(outgoing_edges.length().to_byte())
    node_based_edge_count += incoming_edges.length()
    let turn_bits = incoming_edges.length().to_int64() *
      outgoing_edges.length().to_int64()
    // The next intersection (or the end of the chunk) pads the last byte.
    checksum_bytes += 2L + (turn_bits + 7L) / 8L
    if immutable_turn_inputs && !incoming_edges.is_empty() {
      fill_view_geometries(
        graph,
        intersection,
        geometries,
        outgoing_edges[:],
        reverse_edges[:],
        view_geometries,
      )
    }
    let outgoing_view = outgoing_edges[:]
    let merged_view = merged[:]
    connected_positions.resize(outgoing_edges.length(), -1)
    let mut reuse_turn_permissions = immutable_turn_inputs
    for outgoing in outgoing_edges {
      let flags = graph.get_edge_data(outgoing.edge).flags
      if flags.roundabout || flags.circular {
        reuse_turn_permissions = false
        break
      }
    }
    for incoming in incoming_edges {
      let source = self.nbe_to_ebn[incoming.edge.reinterpret_as_int()]
      let connected = if immutable_turn_inputs {
        @intersection.convert_to_intersection_view_with_reverse_edges(
          graph,
          self.node_data_container,
          expansion.node_restriction_map,
          expansion.obstacles,
          view_geometries[:],
          expansion.turn_lanes,
          incoming,
          outgoing_view,
          merged_view,
          reverse_edges[:],
        )
      } else {
        @intersection.get_connected_roads_for_edge_geometries(
          graph,
          self.node_data_container,
          expansion.node_restriction_map,
          expansion.obstacles,
          expansion.turn_lanes,
          incoming,
          geometry_view,
          merged_view,
        )
      }
      connected_positions.fill(-1)
      // A U-turn can occur twice in the view. Keep its first position.
      for i = connected.length() - 1; i >= 0; i = i - 1 {
        for offset, outgoing in outgoing_edges {
          if outgoing.edge == connected[i].eid {
            connected_positions[offset] = i
            break
          }
        }
      }
      let duplicates = if has_duplicates {
        expansion.way_restriction_map.duplicated_node_ids(
          incoming.node,
          intersection,
        )
      } else {
        no_duplicates
      }
      for offset, outgoing in outgoing_edges {
        let position = connected_positions[offset]
        // The view already checked every exit. Only roundabouts can depend
        // on the difference between the original and view geometry lists.
        let allowed = if reuse_turn_permissions && position >= 0 {
          connected[position].entry_allowed
        } else {
          @intersection.is_turn_allowed_with_reverse_edges(
            graph,
            self.node_data_container,
            expansion.node_restriction_map,
            expansion.obstacles,
            geometry_view,
            expansion.turn_lanes,
            incoming,
            outgoing,
            outgoing_view,
            reverse_edges[:],
          )
        }
        checksum.process_bit(allowed)
        if !allowed {
          continue
        }
        guard position >= 0 else {
          raise @base.exception(
            "allowed turn is missing from the intersection view",
          )
        }
        let turn_roads_on_right = if immutable_turn_inputs {
          roads_on_right
        } else {
          []
        }
        let turn_roads_on_left = if immutable_turn_inputs {
          roads_on_left
        } else {
          []
        }
        let turn = self.describe_turn(
          incoming,
          outgoing,
          connected,
          position,
          turn_roads_on_right,
          turn_roads_on_left,
          geometry_view,
          outgoing_view,
          reverse_edges[:],
          warn,
        )
        let normal_target = self.nbe_to_ebn[outgoing.edge.reinterpret_as_int()]
        let target = if has_duplicates {
          expansion.way_restriction_map.remap_if_restriction_start(
            normal_target,
            incoming.node,
            intersection,
            turn.destination,
            expansion.ebn_count,
          )
        } else {
          normal_target
        }
        emit(
          self.generate_edge(
            expansion.scripting_environment,
            expansion.weight_multiplier,
            source,
            target,
            turn,
            geometry_view,
            !duplicates.is_empty(),
          ),
          incoming.node,
          turn.destination,
          false,
        )

        for duplicate in duplicates {
          let restrictions = if expansion.way_restriction_map.is_restricted(
              duplicate,
              turn.destination,
            ) {
            expansion.way_restriction_map.get_restrictions(
              duplicate,
              turn.destination,
            )
          } else {
            []
          }
          if restrictions.any(restriction => restriction.is_unconditional()) {
            continue
          }
          let from_id = expansion.duplicate_start + duplicate.to_uint()
          let via_target = expansion.way_restriction_map.remap_if_restriction_via(
            normal_target,
            from_id,
            turn.destination,
            expansion.ebn_count,
          )
          emit(
            self.generate_edge(
              expansion.scripting_environment,
              expansion.weight_multiplier,
              from_id,
              via_target,
              turn,
              geometry_view,
              true,
            ),
            incoming.node,
            turn.destination,
            true,
          )
        }
      }
    }
  }
  { byte_count: checksum_bytes, incoming_edges: node_based_edge_count, }
}

///|
fn EdgeBasedGraphFactory::collect_turn(
  self : Self,
  turns : ExpandedTurns,
  expansion : TurnExpansion,
  conditional_restriction_map : @restriction_graph.ConditionalRestrictionMap,
  unresolved_turns : @hashset.HashSet[@model.NodeBasedTurn],
  data : EdgeWithTurnData,
  from : UInt32,
  to : UInt32,
  delayed : Bool,
) -> Unit raise {
  let source = data.edge.source
  let target = data.edge.target
  let via = data.index.via_id
  let location = self.coordinates[via.reinterpret_as_int()]
  if delayed {
    turns.delayed.push(data)
    let duplicate = (source - expansion.duplicate_start).to_uint64()
    if expansion.way_restriction_map.is_restricted(duplicate, to) {
      for
        restriction in expansion.way_restriction_map.get_restrictions(
          duplicate, to,
        ) {
        turns.add_conditional(source, target, location, restriction)
      }
    }
  } else {
    self.transfer_turn(turns, data)
    for
      restriction in conditional_restriction_map.restrictions_to(from, via, to) {
      turns.add_conditional(source, target, location, restriction)
    }
  }
  if !unresolved_turns.is_empty() {
    let node_turn : @model.NodeBasedTurn = { from, via, to, }
    if unresolved_turns.contains(node_turn) {
      append_to_group(turns.maneuver_turns, node_turn, (source, target))
    }
  }
}

///|
fn EdgeBasedGraphFactory::generate_edge_expanded_edges(
  self : EdgeBasedGraphFactory,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  node_restriction_map : @restriction_graph.RestrictionMap,
  conditional_restriction_map : @restriction_graph.ConditionalRestrictionMap,
  way_restriction_map : @restriction_graph.WayRestrictionMap,
  maneuver_overrides : ArrayView[@model.UnresolvedManeuverOverride],
  turn_weight_penalties_filename : String,
  turn_duration_penalties_filename : String,
  turn_penalties_index_filename : String,
  conditional_penalties_filename : String,
  maneuver_overrides_filename : String,
  workers : UInt32,
) -> Int32 raise {
  @base.Log::new(LogInfo).write("Generating edge-expanded edges ").flush()
  let unresolved_turns : @hashset.HashSet[@model.NodeBasedTurn] = @hashset.HashSet([],
  )
  for maneuver in maneuver_overrides {
    for turn in maneuver.turns() {
      unresolved_turns.insert(turn)
    }
  }
  let obstacles = @profile_api.ScriptingEnvironment::state(
      scripting_environment,
    ).obstacle_map
  let suffixes = @model.SuffixTable::SuffixTable(
    scripting_environment.get_name_suffix_list(),
  )
  let turn_lanes = @model.transformTurnLaneMapIntoArrays(
    self.lane_description_map,
  )
  let graph = self.node_based_graph
  let detector = @intersection.MergableRoadDetector::new(
    graph,
    self.node_data_container,
    self.coordinates,
    self.compressed_edges,
    node_restriction_map,
    obstacles,
    turn_lanes,
    self.string_table,
    suffixes,
  )
  let weight_multiplier = scripting_environment
    .get_profile_properties()
    .get_weight_multiplier()
  let turns : ExpandedTurns = {
    turn_weights: [],
    turn_durations: [],
    turn_indices: [],
    delayed: [],
    conditionals: Map([]),
    maneuver_turns: Map([]),
  }
  let node_count = @model.get_number_of_nodes(graph)
  let routing_progress_log = @base.UnbufferedLog::new(LogInfo)
  let progress = @base.Percent::new(
    routing_progress_log.log,
    node_count.reinterpret_as_uint(),
    is_terminal=@sys.stdout_isatty,
  )
  let ebn_count = self.number_of_nodes.to_uint()
  let expansion : TurnExpansion = {
    scripting_environment,
    node_restriction_map,
    way_restriction_map,
    obstacles,
    turn_lanes,
    detector,
    weight_multiplier,
    ebn_count,
    duplicate_start: ebn_count -
    way_restriction_map.number_of_duplicated_nodes().reinterpret_as_uint(),
  }
  let node_based_edge_count = self.expand_turn_ranges(
    expansion,
    node_count,
    workers,
    progress,
    (data, from, to, delayed) => {
      self.collect_turn(
        turns, expansion, conditional_restriction_map, unresolved_turns, data, from,
        to, delayed,
      )
    },
  )
  if node_count != 0 {
    routing_progress_log.flush()
  }

  // Via-way turns follow the ordinary turns in every output array.
  for delayed_turn in turns.delayed {
    self.transfer_turn(turns, delayed_turn)
  }

  let (overrides, sequences) = turns.resolve_maneuver_overrides(
    maneuver_overrides,
  )
  @base.Log::new(LogInfo)
  .write("Sorting and writing \{overrides.length()} maneuver overrides...")
  .flush()
  @model.write_maneuver_overrides(
    maneuver_overrides_filename,
    overrides[:],
    sequences[:],
  )

  @base.Log::new(LogInfo).write("Renumbering turns").flush()
  let conditionals = self.index_conditionals(turns)
  @base.Log::new(LogInfo)
  .write("Writing \{conditionals.length()} conditional turn penalties...")
  .flush()
  @model.write_conditional_restrictions(
    conditional_penalties_filename,
    conditionals[:],
  )
  @model.write_turn_weight_penalty(
    turn_weight_penalties_filename,
    turns.turn_weights[:],
  )
  @model.write_turn_duration_penalty(
    turn_duration_penalties_filename,
    turns.turn_durations[:],
  )
  @model.write_turn_penalties_index(
    turn_penalties_index_filename,
    turns.turn_indices[:],
  )
  node_based_edge_count
}
