// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/components.cpp

///|
struct ComponentsGraph {
  graph : @ds.StaticGraph[@ds.NoEdgeData]
}

///|
impl @model.TarjanGraph for ComponentsGraph with fn get_number_of_nodes(self) {
  self.graph.get_number_of_nodes()
}

///|
impl @model.TarjanGraph for ComponentsGraph with fn get_adjacent_edge_range(
  self,
  node,
) {
  let result : Array[@base.EdgeID] = []
  let edges = self.graph.get_adjacent_edge_range(node)
  for edge in edges.begin().value()..<edges.end().value() {
    result.push(edge.reinterpret_as_uint())
  }
  result[:]
}

///|
impl @model.TarjanGraph for ComponentsGraph with fn get_target(self, edge) {
  self.graph.get_target(edge)
}

///|
fn log_warning(message : String) -> Unit {
  @base.Log::new(@base.LogWarning).write(message).flush()
}

///|
fn log_info(message : String) -> Unit {
  @base.Log::new(@base.LogInfo).write(message).flush()
}

///|
fn path_exists(path : String) -> Bool {
  try {
    let _ = @sys.stat_path(path)
    true
  } catch {
    _ => false
  }
}

///|
fn coordinate_json_number(value : Double) -> String {
  @vm.format_double(value, 'g', 6, false)
}

///|
fn add_line(
  output : StringBuilder,
  from : @geo.Coordinate,
  to : @geo.Coordinate,
  from_id : @base.OSMNodeID,
  to_id : @base.OSMNodeID,
  kind : String,
  first : Bool,
) -> Unit {
  if !first {
    output.write_char(',')
  }
  let from_lon = @geo.to_floating_longitude(from.lon).0
  let from_lat = @geo.to_floating_latitude(from.lat).0
  let to_lon = @geo.to_floating_longitude(to.lon).0
  let to_lat = @geo.to_floating_latitude(to.lat).0
  output.write_string(
    "{\"type\":\"Feature\",\"properties\":{\"from\":\{from_id.value()},\"to\":\{to_id.value()},\"type\":\"\{kind}\"},\"geometry\":{\"type\":\"LineString\",\"coordinates\":[[",
  )
  output.write_string(coordinate_json_number(from_lon))
  output.write_char(',')
  output.write_string(coordinate_json_number(from_lat))
  output.write_string("],[")
  output.write_string(coordinate_json_number(to_lon))
  output.write_char(',')
  output.write_string(coordinate_json_number(to_lat))
  output.write_string("]]}}")
}

///|
fn open_output(path : String) -> Int32 {
  @sys.fileio_open(path, true, true, true, false, false) catch {
    _ => {
      log_warning("Unable to open components file \{path} for writing")
      @env.exit(1)
      0
    }
  }
}

///|
fn write_output(descriptor : Int32, contents : String) -> Unit raise {
  let bytes = @utf8.encode(contents)
  let _ = @sys.fileio_write(descriptor, bytes, bytes.length().to_int64())
}

///|
fn usage(program : String) -> Unit {
  log_warning("Usage: \{program} map.osrm components.geojson")
}

///|
fn main raise {
  @base.get_instance().unmute()
  let args = @env.args()
  if args.length() < 3 {
    usage(args[0])
    @env.exit(1)
  }

  let input_path = args[1]
  let output_path = args[2]
  if path_exists(output_path) {
    log_warning("Components file \{output_path} already exists")
    @env.exit(1)
  }

  let output_descriptor = open_output(output_path)
  defer (@sys.fileio_close(output_descriptor) catch { _ => () })

  let (coordinates, osm_node_ids, input_edges) = @model.read_raw_nb_graph(
    input_path,
  )
  let graph_edges : Array[@ds.InputEdge[@ds.NoEdgeData]] = []
  for input_edge in input_edges {
    if input_edge.source != input_edge.target {
      if input_edge.flags.forward {
        graph_edges.push({
          source: input_edge.source,
          target: input_edge.target,
          data: @ds.NoEdgeData,
        })
      }
      if input_edge.flags.backward {
        graph_edges.push({
          source: input_edge.target,
          target: input_edge.source,
          data: @ds.NoEdgeData,
        })
      }
    }
  }
  graph_edges.sort()
  let graph = @ds.StaticGraph::new(
    osm_node_ids.size().reinterpret_as_uint(),
    graph_edges,
  )
  let tarjan_graph = ComponentsGraph::{ graph, }
  let tarjan = @model.TarjanSCC::new(tarjan_graph)
  log_info("Starting SCC graph traversal")
  tarjan.run()

  log_info("Identified: \{tarjan.get_number_of_components()} components")
  log_info("Identified \{tarjan.get_size_one_count()} size one components")

  let output = StringBuilder()
  output.write_string("{\"type\":\"FeatureCollection\",\"features\":[")
  let mut first = true
  let mut total_network_length = 0UL
  for source in 0..<graph.get_number_of_nodes() {
    let source_node = source.reinterpret_as_uint()
    let edges = graph.get_adjacent_edge_range(source_node)
    for edge in edges.begin().value()..<edges.end().value() {
      let target = graph.get_target(edge.reinterpret_as_uint())
      if source_node < target ||
        graph.find_edge(target, source_node) == @base.SPECIAL_EDGEID {
        let distance = @geo.great_circle_distance(
          coordinates[source],
          coordinates[target.reinterpret_as_int()],
        )
        total_network_length = (total_network_length.to_double() +
        100.0 * distance).to_uint64()
        let source_component = tarjan.get_component_id(source_node)
        let target_component = tarjan.get_component_id(target)
        let source_size = tarjan.get_component_size(source_component)
        let target_size = tarjan.get_component_size(target_component)
        let smallest = if source_size < target_size {
          source_size
        } else {
          target_size
        }
        if smallest < 1000U {
          let kind = if source_component == target_component {
            "inner"
          } else {
            "border"
          }
          add_line(
            output,
            coordinates[source],
            coordinates[target.reinterpret_as_int()],
            osm_node_ids[source],
            osm_node_ids[target.reinterpret_as_int()],
            kind,
            first,
          )
          first = false
        }
      }
    }
  }
  output.write_string("]}")
  write_output(output_descriptor, output.to_string())
  log_info(
    "Total network distance: \{total_network_length / 100UL / 1000UL} km",
  )
}
