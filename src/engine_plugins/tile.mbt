// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/tile.hpp, src/engine/plugins/tile.cpp

///|
pub struct TilePlugin {
  base : BasePlugin
}

///|
pub fn TilePlugin::new() -> TilePlugin {
  { base: BasePlugin::new(), }
}

///|
const MIN_ZOOM_FOR_TURNS : UInt32 = 15

///|
priv struct TileBounds {
  min_x : Double
  min_y : Double
  max_x : Double
  max_y : Double
}

///|
fn TileBounds::project(
  bounds : TileBounds,
  coordinate : @geo.Coordinate,
) -> @geo.Point {
  let geographic = @geo.FloatCoordinate::from_coordinate(coordinate)
  let x = geographic.lon.0 * @geo.DEGREE_TO_PX
  let y = @geo.lat_to_y(geographic.lat) * @geo.DEGREE_TO_PX
  let width = bounds.max_x - bounds.min_x
  let height = bounds.max_y - bounds.min_y
  @geo.Point::new(
    round_half_away_from_zero(
      (x - bounds.min_x) *
      @geo.TILE_SIZE /
      width *
      @base.EXTENT /
      @geo.TILE_SIZE,
    ),
    round_half_away_from_zero(
      (bounds.max_y - y) *
      @geo.TILE_SIZE /
      height *
      @base.EXTENT /
      @geo.TILE_SIZE,
    ),
  )
}

///|
fn tile_point_visible(point : @geo.Point) -> Bool {
  let min = -@base.BUFFER
  let max = @base.EXTENT + @base.BUFFER
  point.x > min && point.x < max && point.y > min && point.y < max
}

///|
fn tile_point_covered(point : @geo.Point) -> Bool {
  let min = -@base.BUFFER
  let max = @base.EXTENT + @base.BUFFER
  point.x >= min && point.x <= max && point.y >= min && point.y <= max
}

///|
fn tile_pixel(point : @geo.Point) -> (Int32, Int32) {
  (point.x.to_int(), point.y.to_int())
}

///|
fn clip_tile_segment(
  start : @geo.Point,
  end : @geo.Point,
) -> (@geo.Point, @geo.Point)? {
  if tile_point_covered(start) && tile_point_covered(end) {
    return Some((start, end))
  }
  let min = -@base.BUFFER
  let max = @base.EXTENT + @base.BUFFER
  let dx = end.x - start.x
  let dy = end.y - start.y
  let mut enter = 0.0
  let mut exit = 1.0
  let mut entry = start
  let mut departure = end
  // Restrict the parameter interval against each side of the buffered tile.
  for
    i, (direction, distance) in [
      (-dx, start.x - min),
      (dx, max - start.x),
      (-dy, start.y - min),
      (dy, max - start.y),
    ] {
    if direction == 0.0 {
      if distance < 0.0 {
        return None
      }
      continue
    }
    let t = distance / direction
    let entering = direction < 0.0
    if (entering && t > exit) || (!entering && t < enter) {
      return None
    }
    if (entering && t > enter) || (!entering && t < exit) {
      let boundary = if i % 2 == 0 { min } else { max }
      let point = if i < 2 {
        @geo.Point::new(
          boundary,
          (start.y + (boundary - start.x) * dy / dx).clamp(min~, max~),
        )
      } else {
        @geo.Point::new(
          (start.x + (boundary - start.y) * dx / dy).clamp(min~, max~),
          boundary,
        )
      }
      if entering {
        enter = t
        entry = point
      } else {
        exit = t
        departure = point
      }
    }
  }
  Some((entry, departure))
}

///|
fn clip_tile_lines(
  points : ArrayView[@geo.Point],
) -> Array[Array[(Int32, Int32)]] {
  let lines = []
  let mut line = []
  for i in 1..<points.length() {
    let start = points[i - 1]
    let end = points[i]
    if clip_tile_segment(start, end) is Some((from, to)) {
      let from = tile_pixel(from)
      let to = tile_pixel(to)
      if line.last() != Some(from) {
        line.push(from)
      }
      if from != to {
        line.push(to)
      }
    }
    if !tile_point_covered(end) {
      if line.length() >= 2 {
        lines.push(line)
      }
      line = []
    }
  }
  if line.length() >= 2 {
    lines.push(line)
  }
  lines
}

///|
fn tile_varint(output : Array[Byte], value : UInt64) -> Unit {
  for rest = value; rest >= 128UL; rest = rest >> 7 {
    output.push(((rest & 127UL) | 128UL).to_byte())
  } nobreak {
    output.push(rest.to_byte())
  }
}

///|
fn tile_uint_field(
  output : Array[Byte],
  field : UInt64,
  value : UInt64,
) -> Unit {
  tile_varint(output, field << 3)
  tile_varint(output, value)
}

///|
fn tile_bytes_field(
  output : Array[Byte],
  field : UInt64,
  value : ArrayView[Byte],
) -> Unit {
  tile_varint(output, (field << 3) | 2UL)
  tile_varint(output, value.length().to_uint64())
  output.append(value)
}

///|
fn tile_string_field(
  output : Array[Byte],
  field : UInt64,
  value : String,
) -> Unit {
  let bytes = @utf8.encode(value)
  tile_varint(output, (field << 3) | 2UL)
  tile_varint(output, bytes.length().to_uint64())
  for byte in bytes {
    output.push(byte)
  }
}

///|
fn tile_zigzag(value : Int32) -> UInt64 {
  ((value << 1) ^ (value >> 31)).reinterpret_as_uint().to_uint64()
}

///|
#derive(Eq, Hash)
priv enum TileValue {
  Text(String)
  FloatBits(UInt32)
  DoubleBits(UInt64)
  Unsigned(UInt32)
  Signed(Int32)
  Boolean(Bool)
}

///|
fn TileValue::encode(value : TileValue) -> Array[Byte] {
  let bytes = []
  match value {
    Text(text) => tile_string_field(bytes, 1UL, text)
    FloatBits(bits) => {
      tile_varint(bytes, 21UL)
      for i in 0..<4 {
        bytes.push((bits >> (8 * i)).to_byte())
      }
    }
    DoubleBits(bits) => {
      tile_varint(bytes, 25UL)
      for i in 0..<8 {
        bytes.push((bits >> (8 * i)).to_byte())
      }
    }
    Unsigned(value) => tile_uint_field(bytes, 5UL, value.to_uint64())
    Signed(value) => tile_uint_field(bytes, 6UL, tile_zigzag(value))
    Boolean(value) => tile_uint_field(bytes, 7UL, if value { 1UL } else { 0UL })
  }
  bytes
}

///|
priv struct TileLayer {
  name : String
  keys : ArrayView[String]
  features : Array[Byte]
  values : Array[TileValue]
  value_indexes : Map[TileValue, Int32]
}

///|
fn TileLayer::new(name : String, keys : ArrayView[String]) -> TileLayer {
  { name, keys, features: [], values: [], value_indexes: {}, }
}

///|
fn TileLayer::add_feature(
  layer : TileLayer,
  id : UInt64?,
  geometry_type : UInt64,
  geometry : ArrayView[Byte],
  properties : ArrayView[TileValue],
) -> Unit {
  let feature = []
  if id is Some(value) {
    tile_uint_field(feature, 1UL, value)
  }
  tile_uint_field(feature, 3UL, geometry_type)
  tile_bytes_field(feature, 4UL, geometry)
  if !properties.is_empty() {
    let tags = []
    for key, value in properties {
      let index = match layer.value_indexes.get(value) {
        Some(index) => index
        None => {
          let index = layer.values.length()
          layer.values.push(value)
          layer.value_indexes[value] = index
          index
        }
      }
      tile_varint(tags, key.to_uint64())
      tile_varint(tags, index.to_uint64())
    }
    tile_bytes_field(feature, 2UL, tags)
  }
  tile_bytes_field(layer.features, 2UL, feature)
}

///|
fn TileLayer::write(layer : TileLayer, tile : Array[Byte]) -> Unit {
  if layer.features.is_empty() {
    return
  }
  let message = []
  tile_uint_field(message, 15UL, 2UL)
  tile_string_field(message, 1UL, layer.name)
  tile_uint_field(message, 5UL, @base.EXTENT.to_uint64())
  message.append(layer.features)
  for key in layer.keys {
    tile_string_field(message, 3UL, key)
  }
  for value in layer.values {
    tile_bytes_field(message, 4UL, value.encode())
  }
  tile_bytes_field(tile, 3UL, message)
}

///|
fn tile_point_geometry(point : (Int32, Int32)) -> Array[Byte] {
  let geometry = []
  tile_varint(geometry, 9UL) // MoveTo with one point.
  tile_varint(geometry, tile_zigzag(point.0))
  tile_varint(geometry, tile_zigzag(point.1))
  geometry
}

///|
fn tile_line_geometry(lines : ArrayView[Array[(Int32, Int32)]]) -> Array[Byte] {
  let geometry = []
  let mut cursor_x = 0
  let mut cursor_y = 0
  for line in lines {
    for i, point in line {
      if i == 0 {
        tile_varint(geometry, 9UL) // MoveTo.
      } else if i == 1 {
        tile_varint(geometry, ((line.length() - 1).to_uint64() << 3) | 2UL) // LineTo.
      }
      let (x, y) = point
      tile_varint(geometry, tile_zigzag(x - cursor_x))
      tile_varint(geometry, tile_zigzag(y - cursor_y))
      cursor_x = x
      cursor_y = y
    }
  }
  geometry
}

///|
fn add_tile_speed(
  layer : TileLayer,
  id : UInt64,
  start : @geo.Point,
  end : @geo.Point,
  length : Double,
  weight : @base.SegmentWeight,
  duration : @base.SegmentDuration,
  datasource : String,
  name : String,
  is_small : Bool,
  is_startpoint : Bool,
) -> Bool {
  let lines = clip_tile_lines([start, end])
  if lines.is_empty() {
    return false
  }
  let weight = @base.from_alias(weight).to_double()
  let duration = @base.from_alias(duration).to_double()
  let speed = round_half_away_from_zero(length / duration * 10.0 * 3.6).to_uint()
  let rate = round_half_away_from_zero(length / weight * 10.0).to_uint()
  // Numeric attributes share an index keyed at single precision.
  let weight = @float.Float::from_double(weight / 10.0).to_double()
  let duration = @float.Float::from_double(duration / 10.0).to_double()
  let rate = @float.Float::from_double(rate.to_double() / 10.0).to_double()
  layer.add_feature(Some(id), 2UL, tile_line_geometry(lines), [
    Unsigned(speed.min(127U)),
    Boolean(is_small),
    Text(datasource),
    DoubleBits(weight.reinterpret_as_uint64()),
    DoubleBits(duration.reinterpret_as_uint64()),
    Text(name),
    DoubleBits(rate.reinterpret_as_uint64()),
    Boolean(is_startpoint),
  ])
  true
}

///|
fn encode_tile_speeds(
  tile : Array[Byte],
  facade : &@engine_datafacade.BaseDataFacade,
  bounds : TileBounds,
  edges : ArrayView[@engine_datafacade.RTreeLeaf],
  edge_indices : ArrayView[Int32],
) -> Unit raise {
  let layer = TileLayer::new("speeds", [
    "speed", "is_small", "datasource", "weight", "duration", "name", "rate", "is_startpoint",
  ])
  let mut id = 1UL
  for edge_index in edge_indices {
    let edge = edges[edge_index]
    let forward = edge.forward_segment_id
    let geometry = facade.get_geometry_index(forward.id).id
    let a = facade.get_coordinate_of_node(edge.u)
    let b = facade.get_coordinate_of_node(edge.v)
    let length = @geo.great_circle_distance(a, b)
    let start = bounds.project(a)
    let end = bounds.project(b)
    let forward_weights = facade.get_uncompressed_forward_weights(geometry)
    let reverse_weights = facade.get_uncompressed_reverse_weights(geometry)
    let forward_durations = facade.get_uncompressed_forward_durations(geometry)
    let reverse_durations = facade.get_uncompressed_reverse_durations(geometry)
    let forward_datasources = facade.get_uncompressed_forward_datasources(
      geometry,
    )
    let reverse_datasources = facade.get_uncompressed_reverse_datasources(
      geometry,
    )
    let position = edge.fwd_segment_position.to_int()
    let forward_weight = forward_weights[position]
    let reverse_weight = reverse_weights[reverse_weights.length() - position - 1]
    let forward_duration = forward_durations[position]
    let reverse_duration = reverse_durations[reverse_durations.length() -
      position -
      1]
    let forward_datasource = forward_datasources[position]
    let reverse_datasource = reverse_datasources[reverse_datasources.length() -
      position -
      1]
    let component = facade.get_component_id(forward.id)
    let name = facade.get_name_for_id(facade.get_name_index(forward.id))
    if @base.from_alias(forward_duration) != 0U &&
      forward.enabled &&
      add_tile_speed(
        layer,
        id,
        start,
        end,
        length,
        forward_weight,
        forward_duration,
        facade.get_datasource_name(forward_datasource),
        name,
        component.is_tiny,
        edge.is_startpoint,
      ) {
      id += 1UL
    }
    if @base.from_alias(reverse_duration) != 0U &&
      edge.reverse_segment_id.enabled &&
      add_tile_speed(
        layer,
        id,
        end,
        start,
        length,
        reverse_weight,
        reverse_duration,
        facade.get_datasource_name(reverse_datasource),
        name,
        component.is_tiny,
        edge.is_startpoint,
      ) {
      id += 1UL
    }
  }
  layer.write(tile)
}

///|
fn encode_tile_turns(
  tile : Array[Byte],
  bounds : TileBounds,
  turns : ArrayView[@routing.TurnData],
) -> Unit {
  let layer = TileLayer::new("turns", [
    "bearing_in", "turn_angle", "cost", "weight", "type", "modifier",
  ])
  let mut id = 0UL
  for turn in turns {
    let point = bounds.project(turn.coordinate)
    if !tile_point_visible(point) {
      continue
    }
    id += 1UL
    let cost = @float.Float::from_double(
      @base.from_alias(turn.duration).to_double() / 10.0,
    )
    let weight = @float.Float::from_double(
      @base.from_alias(turn.weight).to_double() / 10.0,
    )
    let instruction = turn.turn_instruction
    layer.add_feature(Some(id), 1UL, tile_point_geometry(tile_pixel(point)), [
      Signed(turn.in_angle),
      Signed(turn.turn_angle),
      FloatBits(cost.reinterpret_as_uint()),
      FloatBits(weight.reinterpret_as_uint()),
      Text(@model.internalInstructionTypeToString(instruction.turn_type())),
      Text(
        @model.instructionModifierToString(
          instruction.direction_modifier_value(),
        ),
      ),
    ])
  }
  layer.write(tile)
}

///|
fn encode_tile_nodes(
  tile : Array[Byte],
  facade : &@engine_datafacade.BaseDataFacade,
  bounds : TileBounds,
  edges : ArrayView[@engine_datafacade.RTreeLeaf],
) -> Unit {
  let nodes = []
  for edge in edges {
    nodes.push(edge.u)
    nodes.push(edge.v)
  }
  nodes.sort()
  let layer = TileLayer::new("osmnodes", [])
  for i, node in nodes {
    if i > 0 && node == nodes[i - 1] {
      continue
    }
    let point = bounds.project(facade.get_coordinate_of_node(node))
    if tile_point_visible(point) {
      let id = @base.from_alias(facade.get_osm_node_id_of_node(node))
      layer.add_feature(Some(id), 1UL, tile_point_geometry(tile_pixel(point)), [])
    }
  }
  layer.write(tile)
}

///|
fn encode_tile_internal_nodes(
  tile : Array[Byte],
  facade : &@engine_datafacade.BaseDataFacade,
  bounds : TileBounds,
  segregated_nodes : ArrayView[@base.NodeID],
) -> Unit {
  let layer = TileLayer::new("internal-nodes", [])
  for node in segregated_nodes {
    let geometry = facade.get_geometry_index(node)
    let nodes = if geometry.forward {
      facade.get_uncompressed_forward_geometry(geometry.id)
    } else {
      facade.get_uncompressed_reverse_geometry(geometry.id)
    }
    let points = Array::makei(nodes.length(), i => {
      bounds.project(facade.get_coordinate_of_node(nodes[i]))
    })
    let lines = clip_tile_lines(points)
    if !lines.is_empty() {
      layer.add_feature(None, 2UL, tile_line_geometry(lines), [])
    }
  }
  layer.write(tile)
}

///|
pub fn[Algorithms : @routing.RoutingAlgorithmsInterface] TilePlugin::handle_request(
  _self : TilePlugin,
  algorithms : Algorithms,
  parameters : @engine_api.TileParameters,
  result : @ref.Ref[@engine_api.ResultT],
) -> @base.Status raise {
  @base.assertion(parameters.is_valid(), "Invalid tile parameters")
  guard result.val is String(previous) else {
    raise @base.exception("Tile response requires a binary result")
  }
  let facade = algorithms.get_facade()
  let x = parameters.x.reinterpret_as_int()
  let y = parameters.y.reinterpret_as_int()
  let z = parameters.z.reinterpret_as_int()
  let (west, south, east, north) = @geo.xyz_to_wgs84(
    x,
    y,
    z,
    mercator_buffer=(@geo.TILE_SIZE * 0.10).to_int(),
  )
  let edges = facade.get_edges_in_box(
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(west),
      @geo.FloatLatitude(south),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(east),
      @geo.FloatLatitude(north),
    ),
  )
  let segregated_nodes = []
  for edge in edges {
    let segment = edge.forward_segment_id
    if segment.enabled && facade.is_segregated(segment.id) {
      segregated_nodes.push(segment.id)
    }
  }
  let edge_indices = Array::makei(edges.length(), i => i)
  @base.std_sort(edge_indices, (left, right) => {
    let a = edges[left]
    let b = edges[right]
    if a.u != b.u {
      a.u < b.u
    } else {
      a.v < b.v
    }
  })
  let turns = if parameters.z >= MIN_ZOOM_FOR_TURNS &&
    algorithms.has_get_tile_turns() {
    algorithms.get_tile_turns(edges, edge_indices)
  } else {
    []
  }
  let (min_x, min_y, max_x, max_y) = @geo.xyz_to_mercator(x, y, z)
  let bounds = { min_x, min_y, max_x, max_y, }
  let tile = []
  encode_tile_speeds(tile, facade, bounds, edges, edge_indices)
  if !turns.is_empty() {
    encode_tile_turns(tile, bounds, turns)
  }
  encode_tile_nodes(tile, facade, bounds, edges)
  encode_tile_internal_nodes(tile, facade, bounds, segregated_nodes)
  result.val = String(previous + Bytes::from_array(tile))
  Ok
}
