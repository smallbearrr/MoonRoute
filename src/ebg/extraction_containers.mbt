// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_containers.hpp, src/extractor/extraction_containers.cpp

///|
pub type NodeIDVector = Array[@base.OSMNodeID]

///|
pub type NodeVector = Array[@model.QueryNode]

///|
pub type EdgeVector = Array[@model.InternalExtractorEdge]

///|
pub type AnnotationDataVector = Array[@model.NodeBasedEdgeAnnotation]

///|
pub type NameCharData = Array[Byte]

///|
pub type NameOffsets = Array[Int32]

///|
pub type WayIDVector = Array[@base.OSMWayID]

///|
pub type WayNodeIDOffsets = Array[Int32]

///|
/// Holds the collected input and the nodes, edges and relations prepared for
/// the node-based graph.
pub(all) struct ExtractionContainers {
  used_node_id_list : NodeIDVector
  all_nodes_list : NodeVector
  all_edges_list : EdgeVector
  all_edges_annotation_data_list : AnnotationDataVector
  name_char_data : NameCharData
  name_offsets : NameOffsets
  ways_list : WayIDVector
  /// Offsets into the collected node IDs, with a terminal offset.
  way_node_id_offsets : WayNodeIDOffsets
  mut max_internal_node_id : UInt32
  used_edges : Array[@model.NodeBasedEdge]
  restrictions_list : Array[@model.InputTurnRestriction]
  turn_restrictions : Array[@model.TurnRestriction]
  external_maneuver_overrides_list : Array[@model.InputManeuverOverride]
  internal_maneuver_overrides : Array[@model.UnresolvedManeuverOverride]
  used_nodes : NodeVector
}

///|
pub fn ExtractionContainers::new() -> ExtractionContainers {
  {
    used_node_id_list: [],
    all_nodes_list: [],
    all_edges_list: [],
    all_edges_annotation_data_list: [],
    name_char_data: [],
    // Five empty strings followed by the terminal byte offset.
    name_offsets: [0, 0, 0, 0, 0, 0],
    ways_list: [],
    way_node_id_offsets: [0],
    max_internal_node_id: 0,
    used_edges: [],
    restrictions_list: [],
    turn_restrictions: [],
    external_maneuver_overrides_list: [],
    internal_maneuver_overrides: [],
    used_nodes: [],
  }
}

///|
/// Prepares a collected batch in place and writes its street name index.
/// The way offsets and unfiltered node list are consumed during preparation.
pub fn ExtractionContainers::prepare_data(
  self : ExtractionContainers,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  names_data_path : String,
) -> Unit raise {
  let restriction_ways = extraction_stage(
    "Collecting way information on \{self.restrictions_list.length()} restrictions...",
    () => self.identify_restriction_ways(),
  )
  let override_ways = extraction_stage(
    "Collecting way information on \{self.external_maneuver_overrides_list.length()} maneuver overrides...",
    () => self.identify_maneuver_override_ways(),
  )
  let obstacles = @profile_api.ScriptingEnvironment::state(
      scripting_environment,
    ).obstacle_map
  obstacles.preProcess(self.used_node_id_list[:], self.way_node_id_offsets[:])

  self.ways_list.clear()
  self.ways_list.shrink_to_fit()
  self.way_node_id_offsets.clear()
  self.way_node_id_offsets.shrink_to_fit()

  self.prepare_nodes()
  self.prepare_edges(scripting_environment)
  obstacles.fixupNodes(self.used_node_id_list[:])

  extraction_stage(
    "Collecting node information on \{self.external_maneuver_overrides_list.length()} maneuver overrides...",
    () => self.prepare_maneuver_overrides(override_ways),
  )
  extraction_stage(
    "Collecting node information on \{self.restrictions_list.length()} restrictions...",
    () => self.prepare_restrictions(restriction_ways),
  )
  extraction_stage("writing street name index ... ", () => {
    let offsets = self.name_offsets.map(offset => offset.reinterpret_as_uint())
    let data = @model.IndexedData::new(offsets[:], self.name_char_data[:])
    @model.write_names(names_data_path, @model.StringTable::new(data))
  })
}

///|
fn[T] extraction_stage(message : String, run : () -> T raise?) -> T raise? {
  let log = @base.UnbufferedLog::new(LogInfo)
  ignore(log.write(message))
  let timer = @bench.monotonic_clock_start()
  let result = run()
  log
  .write("ok, after \{@bench.monotonic_clock_end(timer) / 1_000_000.0}s")
  .flush()
  result
}

///|
fn ExtractionContainers::prepare_nodes(self : ExtractionContainers) -> Unit {
  let ids = self.used_node_id_list
  let nodes = self.all_nodes_list
  extraction_stage("Sorting used nodes        ... ", () => ids.sort())
  extraction_stage("Erasing duplicate nodes   ... ", () => ids.dedup())
  extraction_stage("Sorting all nodes         ... ", () => {
    sort_by_packed_key(nodes, (node, _) => node.node_id.value())
  })
  extraction_stage("Building node id map      ... ", () => {
    let original_count = ids.length()
    let mut node_index = 0
    let mut kept = 0
    // Intersect the sorted ID lists, compacting the references in place.
    for id in ids {
      while node_index < nodes.length() && nodes[node_index].node_id < id {
        node_index += 1
      }
      if node_index == nodes.length() {
        break
      }
      if nodes[node_index].node_id == id {
        ids[kept] = id
        kept += 1
        node_index += 1
      }
    }
    ids.truncate(kept)
    let dropped = original_count - kept
    if dropped > 0 {
      @base.Log::new(LogWarning)
      .write(
        "\{dropped} node(s) referenced by ways were not found in the input data and will be ignored",
      )
      .flush()
    }
    self.max_internal_node_id = kept.reinterpret_as_uint()
  })
  extraction_stage("Confirming/Writing used nodes     ... ", () => {
    let mut node_index = 0
    for id in ids {
      while nodes[node_index].node_id < id {
        node_index += 1
      }
      self.used_nodes.push(nodes[node_index])
      node_index += 1
    }
  })
  nodes.clear()
  nodes.shrink_to_fit()
  @base.Log::new(LogInfo)
  .write("Processed \{self.max_internal_node_id} nodes")
  .flush()
}

///|
fn ExtractionContainers::internal_node_id(
  self : ExtractionContainers,
  id : @base.OSMNodeID,
) -> @base.NodeID {
  match self.used_node_id_list.binary_search(id) {
    Ok(index) => index.reinterpret_as_uint()
    Err(_) => @base.SPECIAL_NODEID
  }
}

///|
fn ExtractionContainers::prepare_edges(
  self : ExtractionContainers,
  scripting_environment : &@profile_api.ScriptingEnvironment,
) -> Unit raise {
  let edges = self.all_edges_list
  extraction_stage("Sorting edges by start    ... ", () => {
    sort_by_packed_key(edges, (edge, _) => edge.result.osm_source_id.value())
  })
  extraction_stage("Setting start coords      ... ", () => {
    self.set_source_coordinates()
  })
  extraction_stage("Sorting edges by target   ... ", () => {
    sort_by_packed_key(edges, (edge, _) => edge.result.osm_target_id.value())
  })
  extraction_stage("Computing edge weights    ... ", () => {
    self.compute_edge_weights(scripting_environment)
  })
  extraction_stage("Sorting edges by renumbered start ... ", () => {
    let name_ranks = self.edge_name_ranks()
    sort_by_packed_key(edges, (edge, index) => {
      let result = edge.result
      let target = if result.source == @base.SPECIAL_NODEID {
        0U
      } else {
        result.target
      }
      let name_rank = if result.source == @base.SPECIAL_NODEID ||
        result.target == @base.SPECIAL_NODEID {
        0
      } else {
        let annotation_index = result.annotation_data.reinterpret_as_int()
        let annotation = self.all_edges_annotation_data_list[annotation_index]
        let name_index = annotation.string_view_id.reinterpret_as_int()
        name_ranks[name_index]
      }
      (result.source, target, name_rank, index)
    })
  })
  self.select_directional_edges()
  extraction_stage("Writing used edges       ... ", () => {
    for edge in edges {
      let result = edge.result
      if result.source != @base.SPECIAL_NODEID &&
        result.target != @base.SPECIAL_NODEID {
        self.used_edges.push({
          source: result.source,
          target: result.target,
          weight: result.weight,
          duration: result.duration,
          distance: result.distance,
          geometry_id: result.geometry_id,
          annotation_data: result.annotation_data,
          flags: result.flags,
        })
      }
    }
  })
  @base.Log::new(LogInfo)
  .write(" -- Processed \{self.used_edges.length()} edges")
  .flush()
}

///|
fn ExtractionContainers::set_source_coordinates(
  self : ExtractionContainers,
) -> Unit {
  let nodes = self.used_nodes
  let mut node_index = 0
  for i, edge in self.all_edges_list {
    let result = edge.result
    let osm_id = result.osm_source_id
    while node_index < nodes.length() && nodes[node_index].node_id < osm_id {
      node_index += 1
    }
    // Each collected slot owns its mutable edge record.
    self.all_edges_list[i] = if node_index == nodes.length() ||
      nodes[node_index].node_id != osm_id {
      @base.Log::new(LogDebug)
      .write("Found invalid node reference \{result.source}")
      .flush()
      {
        ..edge,
        result: {
          ..result,
          source: @base.SPECIAL_NODEID,
          osm_source_id: if node_index == nodes.length() {
            @base.special_osm_nodeid
          } else {
            osm_id
          },
        },
      }
    } else if osm_id == result.osm_target_id {
      {
        ..edge,
        result: {
          ..result,
          source: @base.SPECIAL_NODEID,
          target: @base.SPECIAL_NODEID,
        },
      }
    } else {
      let node = nodes[node_index]
      {
        ..edge,
        result: { ..result, source: self.internal_node_id(osm_id), },
        source_coordinate: @geo.Coordinate::new(node.lon, node.lat),
      }
    }
  }
}

///|
fn ExtractionContainers::compute_edge_weights(
  self : ExtractionContainers,
  scripting_environment : &@profile_api.ScriptingEnvironment,
) -> Unit raise {
  let multiplier = scripting_environment
    .get_profile_properties()
    .get_weight_multiplier()
  let nodes = self.used_nodes
  let mut node_index = 0
  for edge in self.all_edges_list {
    let result = edge.result
    if node_index < nodes.length() && result.source == @base.SPECIAL_NODEID {
      continue
    }
    let osm_id = result.osm_target_id
    while node_index < nodes.length() && nodes[node_index].node_id < osm_id {
      node_index += 1
    }
    if node_index == nodes.length() {
      @base.Log::new(LogDebug)
      .write("Found invalid node reference \{result.target}")
      .flush()
      edge.result = { ..result, target: @base.SPECIAL_NODEID, }
      continue
    }
    if nodes[node_index].node_id != osm_id {
      @base.Log::new(LogDebug)
      .write("Found invalid node reference \{osm_id.value()}")
      .flush()
      edge.result = { ..result, target: @base.SPECIAL_NODEID, }
      continue
    }

    let node = nodes[node_index]
    let target_coordinate = @geo.Coordinate::new(node.lon, node.lat)
    let (from, to) = if !result.flags.forward && result.flags.backward {
      (target_coordinate, edge.source_coordinate)
    } else {
      (edge.source_coordinate, target_coordinate)
    }
    let distance = @geo.great_circle_distance(from, to)
    let segment = @profile_api.ExtractionSegment::new(
      from,
      to,
      distance,
      edge.weight_data.call(distance),
      edge.duration_data.call(distance),
      result.flags,
    )
    scripting_environment.process_segment(segment)
    let target = self.internal_node_id(osm_id)
    let oriented = if result.source > target {
      {
        ..result,
        source: target,
        target: result.source,
        flags: {
          ..result.flags,
          forward: result.flags.backward,
          backward: result.flags.forward,
        },
      }
    } else {
      { ..result, target, }
    }
    edge.result = {
      ..oriented,
      weight: @base.to_alias(
        (segment.weight * multiplier).round().to_int().max(1),
      ),
      duration: @base.to_alias(
        (segment.duration * SECOND_TO_DECISECOND).round().to_int().max(1),
      ),
      distance: @base.to_alias(Float::from_double(distance)),
    }
  }
}

///|
fn ExtractionContainers::compare_extracted_edges(
  self : ExtractionContainers,
  lhs : @model.NodeBasedEdgeWithOSM,
  rhs : @model.NodeBasedEdgeWithOSM,
) -> Int32 {
  let by_source = lhs.source.compare(rhs.source)
  if by_source != 0 || lhs.source == @base.SPECIAL_NODEID {
    return by_source
  }
  let by_target = lhs.target.compare(rhs.target)
  if by_target != 0 || lhs.target == @base.SPECIAL_NODEID {
    return by_target
  }
  let left_annotation = self.all_edges_annotation_data_list[lhs.annotation_data.reinterpret_as_int()]
  let right_annotation = self.all_edges_annotation_data_list[rhs.annotation_data.reinterpret_as_int()]
  let left_name = left_annotation.string_view_id
  let right_name = right_annotation.string_view_id
  self.compare_edge_names(left_name, right_name)
}

///|
fn ExtractionContainers::edge_name_ranks(
  self : ExtractionContainers,
) -> Array[Int32] {
  let name_count = self.name_offsets.length() - 1
  let name_ids : Array[Int32] = []
  for name_id in 0..<name_count {
    name_ids.push(name_id)
  }
  name_ids.sort_by((left, right) => {
    self.compare_edge_names(
      left.reinterpret_as_uint(),
      right.reinterpret_as_uint(),
    )
  })
  let ranks : Array[Int32] = []
  for _ in 0..<name_count {
    ranks.push(0)
  }
  let mut rank = 0
  for index, name_id in name_ids {
    if index > 0 &&
      self.compare_edge_names(
        name_ids[index - 1].reinterpret_as_uint(),
        name_id.reinterpret_as_uint(),
      ) !=
      0 {
      rank += 1
    }
    ranks[name_id] = rank
  }
  ranks
}

///|
fn ExtractionContainers::compare_edge_names(
  self : ExtractionContainers,
  left_name : UInt32,
  right_name : UInt32,
) -> Int32 {
  if left_name == right_name {
    return 0
  }
  // Prefer any named edge to the reserved empty name.
  if left_name == @base.EMPTY_STRINGVIEWID {
    return 1
  }
  if right_name == @base.EMPTY_STRINGVIEWID {
    return -1
  }
  let offsets = self.name_offsets
  let left = left_name.reinterpret_as_int()
  let right = right_name.reinterpret_as_int()
  let left_start = offsets[left]
  let right_start = offsets[right]
  let left_len = offsets[left + 1] - left_start
  let right_len = offsets[right + 1] - right_start
  let bytes = self.name_char_data
  for i in 0..<left_len.min(right_len) {
    let by_byte = bytes[left_start + i].compare(bytes[right_start + i])
    if by_byte != 0 {
      return by_byte
    }
  }
  left_len.compare(right_len)
}

///|
fn[T, Key : Compare] sort_by_packed_key(
  values : Array[T],
  key : (T, Int32) -> Key,
) -> Unit {
  let packed : Array[(Key, Int32)] = []
  for index, value in values {
    packed.push((key(value, index), index))
  }
  packed.sort()
  let sorted : Array[T] = []
  for (_, index) in packed {
    sorted.push(values[index])
  }
  for index, value in sorted {
    values[index] = value
  }
}

///|
fn ExtractionContainers::select_directional_edges(
  self : ExtractionContainers,
) -> Unit raise @base.Exception {
  let edges = self.all_edges_list
  let mut i = 0
  while i < edges.length() {
    let first = edges[i].result
    if first.source == @base.SPECIAL_NODEID {
      break
    }
    if first.target == @base.SPECIAL_NODEID {
      i += 1
      continue
    }
    let start = i
    let worst = (@base.maximal_edge_weight, @base.maximal_edge_duration)
    let mut best_forward = worst
    let mut best_backward = worst
    let mut forward_index = -1
    let mut backward_index = -1
    while i < edges.length() {
      let result = edges[i].result
      if result.source != first.source || result.target != first.target {
        break
      }
      let cost = (result.weight, result.duration)
      if result.flags.forward && cost < best_forward {
        forward_index = i
        best_forward = cost
      }
      if result.flags.backward && cost < best_backward {
        backward_index = i
        best_backward = cost
      }
      i += 1
    }

    if forward_index == backward_index {
      if forward_index < 0 {
        raise @base.exception("Edge group has no usable direction")
      }
      let edge = edges[forward_index]
      edge.result = {
        ..edge.result,
        flags: {
          ..edge.result.flags,
          forward: true,
          backward: true,
          is_split: false,
        },
      }
    } else {
      if forward_index >= 0 {
        let edge = edges[forward_index]
        edge.result = {
          ..edge.result,
          flags: {
            ..edge.result.flags,
            forward: true,
            backward: false,
            is_split: backward_index >= 0,
          },
        }
      }
      if backward_index >= 0 {
        let edge = edges[backward_index]
        edge.result = {
          ..edge.result,
          source: edge.result.target,
          target: edge.result.source,
          flags: {
            ..edge.result.flags,
            forward: true,
            backward: false,
            is_split: forward_index >= 0,
          },
        }
      }
    }

    for j in start..<i {
      if j != forward_index && j != backward_index {
        let edge = edges[j]
        edge.result = {
          ..edge.result,
          source: @base.SPECIAL_NODEID,
          target: @base.SPECIAL_NODEID,
        }
      }
    }
  }
}

///|
type ReferencedWays = Map[@base.OSMWayID, @model.NodesOfWay?]

///|
fn mark_referenced_ways(
  ways : ReferencedWays,
  path : @model.InputTurnPath,
) -> Unit {
  ways[path.from()] = None
  ways[path.to()] = None
  if path is AsWayPath(way_path) {
    for id in way_path.via {
      ways[id] = None
    }
  }
}

///|
fn ExtractionContainers::collect_referenced_way_nodes(
  self : ExtractionContainers,
  ways : ReferencedWays,
) -> Unit {
  for i, id in self.ways_list {
    if ways.contains(id) {
      let start = self.way_node_id_offsets[i]
      let end = self.way_node_id_offsets[i + 1]
      ways[id] = Some(
        @model.NodesOfWay::with_values(
          id,
          self.used_node_id_list[start:end].to_owned(),
        ),
      )
    }
  }
}

///|
fn ExtractionContainers::identify_restriction_ways(
  self : ExtractionContainers,
) -> ReferencedWays {
  let ways : ReferencedWays = Map([])
  for restriction in self.restrictions_list {
    mark_referenced_ways(ways, restriction.turn_path)
  }
  self.collect_referenced_way_nodes(ways)
  ways
}

///|
fn ExtractionContainers::identify_maneuver_override_ways(
  self : ExtractionContainers,
) -> ReferencedWays {
  let ways : ReferencedWays = Map([])
  for maneuver_override in self.external_maneuver_overrides_list {
    mark_referenced_ways(ways, maneuver_override.turn_path)
  }
  self.collect_referenced_way_nodes(ways)
  ways
}

///|
fn referenced_way(
  ways : ReferencedWays,
  id : @base.OSMWayID,
  relation : String,
  role : String,
) -> @model.NodesOfWay? {
  match ways.get(id) {
    Some(Some(way)) if way.node_ids.length() >= 2 => Some(way)
    _ => {
      @base.Log::new(LogDebug)
      .write("\{relation} references invalid \{role}: \{id.value()}")
      .flush()
      None
    }
  }
}

///|
fn way_end_neighbor(
  way : @model.NodesOfWay,
  connection : @base.OSMNodeID,
) -> @base.OSMNodeID? {
  if connection == way.first_segment_source_id() {
    Some(way.first_segment_target_id())
  } else if connection == way.last_segment_target_id() {
    Some(way.last_segment_source_id())
  } else {
    None
  }
}

///|
/// Finds the segments touching a shared endpoint. A specified via node
/// disambiguates turns between ways with both endpoints in common.
fn find_turn_nodes(
  from : @model.NodesOfWay,
  next : @model.NodesOfWay,
  via : @base.OSMNodeID,
) -> (@base.OSMNodeID, @base.OSMNodeID, @base.OSMNodeID)? {
  let first = from.first_segment_source_id()
  if (via == @base.special_osm_nodeid || via == first) &&
    way_end_neighbor(next, first) is Some(to) {
    return Some((from.first_segment_target_id(), first, to))
  }
  let last = from.last_segment_target_id()
  if (via == @base.special_osm_nodeid || via == last) &&
    way_end_neighbor(next, last) is Some(to) {
    return Some((from.last_segment_source_id(), last, to))
  }
  None
}

///|
fn ExtractionContainers::resolve_via_node_path(
  self : ExtractionContainers,
  path : @model.InputViaNodePath,
  ways : ReferencedWays,
  relation : String,
) -> @model.TurnPath? {
  guard referenced_way(ways, path.from, relation, "way") is Some(from_way) else {
    return None
  }
  guard referenced_way(ways, path.to, relation, "way") is Some(to_way) else {
    return None
  }
  guard find_turn_nodes(from_way, to_way, path.via) is Some((from, via, to)) &&
    via != @base.special_osm_nodeid else {
    @base.Log::new(LogDebug)
    .write("\{relation} references unconnected way: \{path.from.value()}")
    .flush()
    return None
  }
  Some(
    NodePath({
      from: self.relation_node_id(from, relation),
      via: self.relation_node_id(via, relation),
      to: self.relation_node_id(to, relation),
    }),
  )
}

///|
fn ExtractionContainers::resolve_via_way_path(
  self : ExtractionContainers,
  path : @model.InputViaWayPath,
  ways : ReferencedWays,
  relation : String,
) -> @model.TurnPath? {
  if path.via.is_empty() {
    return None
  }
  guard referenced_way(ways, path.from, relation, "from way") is Some(from_way) else {
    return None
  }
  let via_ways : Array[@model.NodesOfWay] = Array(capacity=path.via.length())
  for id in path.via {
    guard referenced_way(ways, id, relation, "via way") is Some(via_way) else {
      return None
    }
    via_ways.push(via_way)
  }
  guard referenced_way(ways, path.to, relation, "to way") is Some(to_way) else {
    return None
  }
  guard find_turn_nodes(from_way, via_ways[0], @base.special_osm_nodeid)
    is Some((from, via, _)) &&
    via != @base.special_osm_nodeid else {
    @base.Log::new(LogDebug)
    .write(
      "\{relation} has unconnected from and via ways: \{path.from.value()}, \{path.via[0].value()}",
    )
    .flush()
    return None
  }
  let from_id = self.relation_node_id(from, relation)
  let via_ids = [self.relation_node_id(via, relation)]
  let mut next_connection = via
  for way in via_ways {
    if next_connection == way.first_segment_source_id() {
      for i in 1..<way.node_ids.length() {
        via_ids.push(self.relation_node_id(way.node_ids[i], relation))
      }
      next_connection = way.last_segment_target_id()
    } else if next_connection == way.last_segment_target_id() {
      for i = way.node_ids.length() - 2; i >= 0; i = i - 1 {
        via_ids.push(self.relation_node_id(way.node_ids[i], relation))
      }
      next_connection = way.first_segment_source_id()
    } else {
      @base.Log::new(LogDebug)
      .write(
        "\{relation} has unconnected via way: \{way.way_id.value()} to node \{next_connection.value()}",
      )
      .flush()
      return None
    }
  }
  guard way_end_neighbor(to_way, next_connection) is Some(to) else {
    let last = path.via[path.via.length() - 1]
    @base.Log::new(LogDebug)
    .write(
      "\{relation} has unconnected via and to ways: \{last.value()}, \{path.to.value()}",
    )
    .flush()
    return None
  }
  Some(
    WayPath({
      from: from_id,
      via: via_ids,
      to: self.relation_node_id(to, relation),
    }),
  )
}

///|
fn ExtractionContainers::relation_node_id(
  self : ExtractionContainers,
  id : @base.OSMNodeID,
  relation : String,
) -> @base.NodeID {
  let internal = self.internal_node_id(id)
  if internal == @base.SPECIAL_NODEID {
    @base.Log::new(LogDebug)
    .write("\{relation} references invalid node: \{id.value()}")
    .flush()
  }
  internal
}

///|
fn ExtractionContainers::resolve_turn_path(
  self : ExtractionContainers,
  path : @model.InputTurnPath,
  ways : ReferencedWays,
  relation : String,
) -> @model.TurnPath? {
  match path {
    AsNodePath(node_path) =>
      self.resolve_via_node_path(node_path, ways, relation)
    AsWayPath(way_path) => self.resolve_via_way_path(way_path, ways, relation)
  }
}

///|
fn ExtractionContainers::prepare_restrictions(
  self : ExtractionContainers,
  ways : ReferencedWays,
) -> Unit {
  let name = @model.TurnRestriction::name()
  for input in self.restrictions_list {
    let path = self.resolve_turn_path(input.turn_path, ways, name)
    if path is Some(turn_path) && turn_path.valid() {
      let condition = input.condition.map(hours => {
        ..hours,
        times: hours.times.copy(),
        weekdays: hours.weekdays.copy(),
        monthdays: hours.monthdays.copy(),
      })
      self.turn_restrictions.push({
        turn_path,
        is_only: input.is_only,
        condition,
      })
    }
  }
}

///|
fn maneuver_instruction(
  maneuver : String,
  direction : String,
) -> (@model.TurnTypeEnum, @model.DirectionModifierEnum) {
  let turn_type = match maneuver {
    "uturn" | "turn" => @model.Turn
    "continue" => @model.Continue
    "fork" => @model.Fork
    "suppress" => @model.Suppressed
    _ => @model.MaxTurnType
  }
  let modifier = match direction {
    "left" => @model.Left
    "slight_left" => @model.SlightLeft
    "sharp_left" => @model.SharpLeft
    "sharp_right" => @model.SharpRight
    "slight_right" => @model.SlightRight
    "right" => @model.Right
    "straight" => @model.Straight
    _ =>
      if maneuver == "uturn" {
        @model.UTurn
      } else {
        @model.MaxDirectionModifier
      }
  }
  (turn_type, modifier)
}

///|
fn ExtractionContainers::prepare_maneuver_overrides(
  self : ExtractionContainers,
  ways : ReferencedWays,
) -> Unit {
  let name = @model.UnresolvedManeuverOverride::name()
  for input in self.external_maneuver_overrides_list {
    let path = self.resolve_turn_path(input.turn_path, ways, name)
    let instruction_node = self.relation_node_id(input.via_node, name)
    if path is Some(turn_path) {
      let (override_type, direction) = maneuver_instruction(
        input.maneuver,
        input.direction,
      )
      let maneuver_override : @model.UnresolvedManeuverOverride = {
        turn_path,
        instruction_node,
        override_type,
        direction,
      }
      if maneuver_override.valid() {
        self.internal_maneuver_overrides.push(maneuver_override)
      }
    }
  }
}
