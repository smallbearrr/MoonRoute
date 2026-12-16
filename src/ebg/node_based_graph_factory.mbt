// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/node_based_graph_factory.hpp, src/extractor/node_based_graph_factory.cpp

///|
pub struct NodeBasedGraphFactory {
  graph : @model.NodeBasedDynamicGraph
  mut annotation_data : Array[@model.NodeBasedEdgeAnnotation]
  coordinates : Array[@geo.Coordinate]
  osm_node_ids : @model.PackedOSMIDs
  compressed_edge_container : @model.CompressedEdgeContainer
}

///|
/// Takes ownership of the packed node IDs before validating the graph, leaving
/// the input container empty.
pub fn NodeBasedGraphFactory::new(
  scripting_environment : &@profile_api.ScriptingEnvironment,
  turn_restrictions : Array[@model.TurnRestriction],
  maneuver_overrides : Array[@model.UnresolvedManeuverOverride],
  coordinates : Array[@geo.Coordinate],
  osm_node_ids : @model.PackedOSMIDs,
  edge_list : ArrayView[@model.NodeBasedEdge],
  annotation_data : Array[@model.NodeBasedEdgeAnnotation],
) -> NodeBasedGraphFactory raise {
  let stage_timing = @sys.fs_getenv("OSRM_EXTRACT_STAGE_TIMING") is Some("1")
  let report_stage = (name : String, elapsed : Double) => {
    if stage_timing {
      @base.Log::new(@base.LogInfo)
      .write("Stage timing: \{name} \{elapsed / 1000.0}ms")
      .flush()
    }
  }
  let owned_osm_node_ids = @model.PackedOSMIDs::new()
  owned_osm_node_ids.swap(osm_node_ids)
  if edge_list.is_empty() {
    raise @base.exception(
      "Node-based-graph contains no edges." +
      @base.source_ref("src/extractor/node_based_graph_factory.cpp", 38),
    )
  }
  let graph_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let graph = @model.node_based_dynamic_graph_from_edges(
    coordinates.length().reinterpret_as_uint(),
    edge_list,
  )
  if graph_start is Some(start) {
    report_stage(
      "Node-based graph construction",
      @bench.monotonic_clock_end(start),
    )
  }
  let factory : NodeBasedGraphFactory = {
    graph,
    annotation_data,
    coordinates,
    osm_node_ids: owned_osm_node_ids,
    compressed_edge_container: @model.CompressedEdgeContainer::new(),
  }
  let compression_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  GraphCompressor::new().compress(
    scripting_environment,
    @profile_api.ScriptingEnvironment::state(scripting_environment),
    turn_restrictions,
    maneuver_overrides,
    graph,
    factory.annotation_data[:],
    factory.compressed_edge_container,
  )
  if compression_start is Some(start) {
    report_stage("Graph compression", @bench.monotonic_clock_end(start))
  }
  let geometry_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  factory.compress_geometry()
  if geometry_start is Some(start) {
    report_stage("Geometry compression", @bench.monotonic_clock_end(start))
  }
  let annotation_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  factory.compress_annotation_data()
  if annotation_start is Some(start) {
    report_stage("Annotation compression", @bench.monotonic_clock_end(start))
  }
  factory
}

///|
pub fn NodeBasedGraphFactory::get_graph(
  self : NodeBasedGraphFactory,
) -> @model.NodeBasedDynamicGraph {
  self.graph
}

///|
pub fn NodeBasedGraphFactory::get_compressed_edges(
  self : NodeBasedGraphFactory,
) -> @model.CompressedEdgeContainer {
  self.compressed_edge_container
}

///|
pub fn NodeBasedGraphFactory::get_coordinates(
  self : NodeBasedGraphFactory,
) -> Array[@geo.Coordinate] {
  self.coordinates
}

///|
pub fn NodeBasedGraphFactory::get_annotation_data(
  self : NodeBasedGraphFactory,
) -> Array[@model.NodeBasedEdgeAnnotation] {
  self.annotation_data
}

///|
pub fn NodeBasedGraphFactory::get_osm_nodes(
  self : NodeBasedGraphFactory,
) -> @model.PackedOSMIDs {
  self.osm_node_ids
}

///|
pub fn NodeBasedGraphFactory::release_osm_nodes(
  self : NodeBasedGraphFactory,
) -> Unit {
  let empty = try! @model.PackedOSMIDs::new()
  empty.swap(self.osm_node_ids)
}

///|
fn NodeBasedGraphFactory::compress_geometry(
  self : NodeBasedGraphFactory,
) -> Unit raise {
  for node in 0..<@model.get_number_of_nodes(self.graph) {
    let source = node.reinterpret_as_uint()
    for edge in @model.get_adjacent_edge_range(self.graph, source).to_array() {
      let edge_id = edge.reinterpret_as_uint()
      let target = @model.get_target(self.graph, edge_id)
      if source >= target {
        continue
      }
      let edge_data = @model.get_edge_data(self.graph, edge_id)
      let (from, to) = if edge_data.reversed {
        (target, source)
      } else {
        (source, target)
      }
      let forward = @model.find_edge(self.graph, from, to)
      let reverse = @model.find_edge(self.graph, to, from)
      let geometry_id = self.compressed_edge_container.zip_edges(
        forward, reverse,
      )
      @model.get_edge_data(self.graph, forward).geometry_id = @base.GeometryID::new(
        geometry_id, true,
      )
      @model.get_edge_data(self.graph, reverse).geometry_id = @base.GeometryID::new(
        geometry_id, false,
      )
    }
  }
}

///|
fn NodeBasedGraphFactory::compress_annotation_data(
  self : NodeBasedGraphFactory,
) -> Unit {
  let referenced : Map[@base.AnnotationID, Unit] = Map([])
  for node in 0..<@model.get_number_of_nodes(self.graph) {
    for
      edge in @model.get_adjacent_edge_range(
        self.graph,
        node.reinterpret_as_uint(),
      ).to_array() {
      referenced[@model.get_edge_data(self.graph, edge.reinterpret_as_uint()).annotation_data] = ()
    }
  }

  let ids : Array[@base.AnnotationID] = []
  for id in referenced.keys() {
    ids.push(id)
  }
  ids.sort_by((left, right) => {
    let left_annotation = self.annotation_data[left.reinterpret_as_int()]
    let right_annotation = self.annotation_data[right.reinterpret_as_int()]
    if left_annotation.less(right_annotation) {
      -1
    } else if right_annotation.less(left_annotation) {
      1
    } else {
      0
    }
  })

  let remap : Map[@base.AnnotationID, @base.AnnotationID] = Map([])
  let compressed : Array[@model.NodeBasedEdgeAnnotation] = []
  for id in ids {
    let annotation = self.annotation_data[id.reinterpret_as_int()]
    if compressed.is_empty() ||
      compressed[compressed.length() - 1].less(annotation) {
      compressed.push(annotation)
    }
    remap[id] = (compressed.length() - 1).reinterpret_as_uint()
  }

  for node in 0..<@model.get_number_of_nodes(self.graph) {
    for
      edge in @model.get_adjacent_edge_range(
        self.graph,
        node.reinterpret_as_uint(),
      ).to_array() {
      let data = @model.get_edge_data(self.graph, edge.reinterpret_as_uint())
      data.annotation_data = remap.get(data.annotation_data).unwrap()
    }
  }
  self.annotation_data = compressed
}
