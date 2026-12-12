// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/tile.cpp

///|
priv struct TileReader {
  input : BytesView
  mut offset : Int32
}

///|
fn TileReader::read_varint(self : TileReader) -> UInt64 raise {
  let mut value = 0UL
  for shift = 0; shift < 64; shift = shift + 7 {
    if self.offset == self.input.length() {
      fail("truncated vector tile varint")
    }
    let byte = self.input[self.offset].to_uint64()
    self.offset += 1
    if shift == 63 && byte > 1UL {
      fail("invalid vector tile varint")
    }
    value = value | ((byte & 127UL) << shift)
    if byte < 128UL {
      return value
    }
  }
  fail("invalid vector tile varint")
}

///|
fn TileReader::read_bytes(self : TileReader, size : UInt64) -> BytesView raise {
  if size > (self.input.length() - self.offset).to_uint64() {
    fail("truncated vector tile field")
  }
  let start = self.offset
  self.offset += size.to_int()
  self.input[start:self.offset]
}

///|
priv enum TileField {
  Varint(UInt64)
  Fixed64(UInt64)
  Blob(BytesView)
  Fixed32(UInt32)
}

///|
fn tile_fields(input : BytesView) -> Array[(Int32, TileField)] raise {
  let reader = { input, offset: 0, }
  let fields = []
  while reader.offset < input.length() {
    let tag = reader.read_varint()
    let field : TileField = match tag & 7UL {
      0UL => Varint(reader.read_varint())
      1UL => Fixed64(reader.read_bytes(8UL).unsafe_read_uint64_le(0))
      2UL => Blob(reader.read_bytes(reader.read_varint()))
      5UL => Fixed32(reader.read_bytes(4UL).unsafe_read_uint32_le(0))
      _ => fail("unexpected vector tile wire type")
    }
    fields.push(((tag >> 3).to_int(), field))
  }
  fields
}

///|
priv enum TileProperty {
  Text(String)
  F32(Float)
  F64
  U64
  I64(Int64)
  Boolean
}

///|
fn decode_tile_property(bytes : BytesView) -> TileProperty raise {
  match tile_fields(bytes) {
    [(1, Blob(value))] => Text(@utf8.decode(value))
    [(2, Fixed32(value))] => F32(Float::reinterpret_from_uint(value))
    [(3, Fixed64(_))] => F64
    [(4, Varint(value))] => I64(value.reinterpret_as_int64())
    [(5, Varint(_))] => U64
    [(6, Varint(value))] =>
      I64(
        (value >> 1).reinterpret_as_int64() ^
        -(value & 1UL).reinterpret_as_int64(),
      )
    [(7, Varint(_))] => Boolean
    _ => fail("invalid vector tile property")
  }
}

///|
priv struct TestTileFeature {
  id : UInt64?
  geometry_type : UInt64
  properties : Map[String, TileProperty]
}

///|
fn decode_tile_feature(
  bytes : BytesView,
  keys : ArrayView[String],
  values : ArrayView[TileProperty],
) -> TestTileFeature raise {
  let mut id = None
  let mut geometry_type = 0UL
  let properties = Map([])
  for (field, value) in tile_fields(bytes) {
    match (field, value) {
      (1, Varint(value)) => id = Some(value)
      (2, Blob(input)) => {
        let reader = { input, offset: 0, }
        while reader.offset < input.length() {
          let key = reader.read_varint().to_int()
          let value = reader.read_varint().to_int()
          properties[keys[key]] = values[value]
        }
      }
      (3, Varint(value)) => geometry_type = value
      _ => ()
    }
  }
  { id, geometry_type, properties, }
}

///|
priv struct TestTileLayer {
  name : String
  version : UInt64
  extent : UInt64
  keys : Array[String]
  values : Array[TileProperty]
  features : Array[TestTileFeature]
}

///|
fn decode_tile_layer(bytes : BytesView) -> TestTileLayer raise {
  let mut name = ""
  let mut version = 1UL
  let mut extent = 4096UL
  let keys = []
  let values = []
  let feature_bytes = []
  for (field, value) in tile_fields(bytes) {
    match (field, value) {
      (1, Blob(value)) => name = @utf8.decode(value)
      (2, Blob(value)) => feature_bytes.push(value)
      (3, Blob(value)) => keys.push(@utf8.decode(value))
      (4, Blob(value)) => values.push(decode_tile_property(value))
      (5, Varint(value)) => extent = value
      (15, Varint(value)) => version = value
      _ => ()
    }
  }
  let features = []
  for feature in feature_bytes {
    features.push(decode_tile_feature(feature, keys, values))
  }
  { name, version, extent, keys, values, features, }
}

///|
fn read_tile(
  algorithm : @osrm_api.Algorithm,
  dataset : String,
  params : @osrm_api.TileParameters,
  string_only : Bool,
  min_size : Int32,
) -> Array[TestTileLayer] raise {
  let engine = @osrm_api.OSRM::new(fixture_config(algorithm, dataset))
  defer engine.close()
  let (status, bytes) = if string_only {
    engine.tile(params)
  } else {
    let result = @ref.Ref(@engine_api.ResultT::String(b""))
    let status = engine.tile_with_status(params, result)
    let bytes = match result.val {
      String(bytes) => bytes
      _ => fail("expected a vector tile response")
    }
    (status, bytes)
  }
  assert_true(status is @base.Ok)
  assert_true(bytes.length() > min_size)
  let layers = []
  for (field, value) in tile_fields(bytes[:]) {
    if (field, value) is (3, Blob(layer)) {
      layers.push(decode_tile_layer(layer))
    }
  }
  layers
}

///|
fn assert_tile_layer(
  layer : TestTileLayer,
  name : String,
  key_count : Int32,
) -> Unit raise {
  assert_eq(layer.version, 2UL)
  assert_eq(layer.name, name)
  assert_eq(layer.extent.to_double(), @base.EXTENT)
  assert_eq(layer.keys.length(), key_count)
}

///|
fn validate_speed_layer(layer : TestTileLayer) -> Unit raise {
  assert_tile_layer(layer, "speeds", 8)
  assert_true(layer.features.length() > 2500)
  for feature in layer.features {
    assert_true(feature.id is Some(_))
    assert_eq(feature.geometry_type, 2UL)
    assert_false(feature.properties.is_empty())
    let props = feature.properties
    assert_true(props.get("speed") is Some(U64))
    assert_true(props.get("rate") is Some(F64))
    assert_true(props.get("weight") is Some(F64))
    assert_true(props.get("duration") is Some(F64))
    assert_true(props.get("is_small") is Some(Boolean))
    assert_true(props.get("is_startpoint") is Some(Boolean))
    assert_true(props.get("datasource") is Some(Text(_)))
    assert_true(props.get("name") is Some(Text(_)))
  }
  assert_eq(layer.values.filter(value => value is U64).length(), 79)
}

///|
fn validate_turn_layer(layer : TestTileLayer) -> Unit raise {
  assert_tile_layer(layer, "turns", 6)
  assert_true(layer.features.length() > 700)
  for feature in layer.features {
    assert_true(feature.id is Some(_))
    assert_eq(feature.geometry_type, 1UL)
    assert_false(feature.properties.is_empty())
    let props = feature.properties
    assert_true(props.get("bearing_in") is Some(I64(_)))
    assert_true(props.get("turn_angle") is Some(I64(_)))
    assert_true(props.get("weight") is Some(F32(_)))
    assert_true(props.get("cost") is Some(F32(_)))
    assert_true(props.get("type") is Some(Text(_)))
    assert_true(props.get("modifier") is Some(Text(_)))
  }
  assert_eq(layer.values.filter(value => value is F32(_)).length(), 90)
}

///|
fn validate_node_layer(layer : TestTileLayer) -> Unit raise {
  assert_tile_layer(layer, "osmnodes", 0)
  assert_eq(layer.features.length(), 1810)
  for feature in layer.features {
    assert_true(feature.id is Some(_))
    assert_eq(feature.geometry_type, 1UL)
    assert_true(feature.properties.is_empty())
  }
}

///|
fn validate_internal_node_layer(layer : TestTileLayer) -> Unit raise {
  assert_tile_layer(layer, "internal-nodes", 0)
  assert_eq(layer.features.length(), 24)
  for feature in layer.features {
    assert_true(feature.id is None)
    assert_eq(feature.geometry_type, 2UL)
    assert_true(feature.properties.is_empty())
  }
}

///|
fn test_tile(
  algorithm : @osrm_api.Algorithm,
  dataset : String,
  string_only : Bool,
) -> Unit raise {
  let layers = read_tile(
    algorithm,
    dataset,
    { x: 17059U, y: 11948U, z: 15U, },
    string_only,
    114000,
  )
  validate_speed_layer(layers[0])
  validate_turn_layer(layers[1])
  validate_node_layer(layers[2])
  validate_internal_node_layer(layers[3])
}

///|
fn tile_text(value : TileProperty) -> String raise {
  match value {
    Text(value) => value
    _ => fail("expected a string tile property")
  }
}

///|
fn tile_f32(value : TileProperty) -> Float raise {
  match value {
    F32(value) => value
    _ => fail("expected a float tile property")
  }
}

///|
fn tile_i64(value : TileProperty) -> Int64 raise {
  match value {
    I64(value) => value
    _ => fail("expected a signed integer tile property")
  }
}

///|
fn test_tile_turns(
  algorithm : @osrm_api.Algorithm,
  dataset : String,
  string_only : Bool,
) -> Unit raise {
  let layers = read_tile(
    algorithm,
    dataset,
    { x: 272953U, y: 191177U, z: 19U, },
    string_only,
    128,
  )
  let layer = layers[1]
  assert_eq(layer.name, "turns")
  let costs = []
  let weights = []
  let types = []
  let modifiers = []
  let angles = []
  let bearings = []
  for feature in layer.features {
    let props = feature.properties
    costs.push(tile_f32(props["cost"]))
    weights.push(tile_f32(props["weight"]))
    angles.push(tile_i64(props["turn_angle"]))
    bearings.push(tile_i64(props["bearing_in"]))
    types.push(tile_text(props["type"]))
    modifiers.push(tile_text(props["modifier"]))
  }
  costs.sort()
  weights.sort()
  types.sort_by((left, right) => left.lexical_compare(right))
  modifiers.sort_by((left, right) => left.lexical_compare(right))
  angles.sort()
  bearings.sort()
  let penalties : Array[Float] = [
    0.0, 0.0, 0.0, 0.0, 0.1, 0.1, 0.3, 0.4, 0.6, 0.6, 2.7, 3.5, 5.3, 5.5, 5.8, 9.1,
    9.2, 9.2,
  ]
  assert_eq(costs, penalties)
  assert_eq(weights, penalties)
  assert_eq(types, [
    "(noturn)", "(noturn)", "(noturn)", "(noturn)", "(suppressed)", "(suppressed)",
    "end of road", "end of road", "fork", "fork", "turn", "turn", "turn", "turn",
    "turn", "turn", "turn", "turn",
  ])
  assert_eq(modifiers, [
    "left", "left", "left", "left", "right", "right", "right", "right", "sharp left",
    "sharp right", "slight left", "slight left", "slight right", "slight right",
    "straight", "straight", "straight", "straight",
  ])
  assert_eq(angles, [
    -122L, -120L, -117L, -65L, -58L, -30L, -28L, -2L, -2L, 2L, 2L, 28L, 30L, 58L,
    65L, 117L, 120L, 122L,
  ])
  assert_eq(bearings, [
    49L, 49L, 107L, 107L, 169L, 169L, 171L, 171L, 229L, 229L, 257L, 257L, 286L, 286L,
    349L, 349L, 351L, 351L,
  ])
}

///|
fn test_tile_speeds(
  algorithm : @osrm_api.Algorithm,
  dataset : String,
  string_only : Bool,
) -> Unit raise {
  let layers = read_tile(
    algorithm,
    dataset,
    { x: 136477U, y: 95580U, z: 18U, },
    string_only,
    128,
  )
  let layer = layers[0]
  assert_eq(layer.name, "speeds")
  let names = []
  for feature in layer.features {
    names.push(tile_text(feature.properties["name"]))
  }
  names.sort_by((left, right) => left.lexical_compare(right))
  assert_eq(names, [
    "Avenue du Carnier", "Avenue du Carnier", "Avenue du Carnier", "Avenue du Carnier",
    "Avenue du Carnier", "Avenue du Maréchal Foch", "Avenue du Maréchal Foch",
    "Avenue du Maréchal Foch", "Avenue du Maréchal Foch", "Avenue du Maréchal Foch",
    "Avenue du Maréchal Foch", "Avenue du Professeur Langevin", "Avenue du Professeur Langevin",
    "Avenue du Professeur Langevin", "Montée de la Crémaillère", "Montée de la Crémaillère",
    "Rue Jules Ferry", "Rue Jules Ferry", "Rue Professeur Calmette", "Rue Professeur Calmette",
  ])
}

///|
fn test_tile_node(
  algorithm : @osrm_api.Algorithm,
  dataset : String,
  string_only : Bool,
) -> Unit raise {
  let layers = read_tile(
    algorithm,
    dataset,
    { x: 272953U, y: 191177U, z: 19U, },
    string_only,
    128,
  )
  let layer = layers[2]
  assert_eq(layer.name, "osmnodes")
  let ids = layer.features.map(feature => feature.id.unwrap_or(0UL))
  ids.sort()
  assert_eq(ids, [
    25191722UL, 25191725UL, 357300400UL, 1737389138UL, 1737389140UL, 2241375220UL,
  ])
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_ch_old_api" {
  test_tile(CH, "ch", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_ch_new_api" {
  test_tile(CH, "ch", false)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_mld_old_api" {
  test_tile(MLD, "mld", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_mld_new_api" {
  test_tile(MLD, "mld", false)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_turns_ch_old_api" {
  test_tile_turns(CH, "ch", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_turns_ch_new_api" {
  test_tile_turns(CH, "ch", false)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_turns_mld_old_api" {
  test_tile_turns(MLD, "mld", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_turns_mld_new_api" {
  test_tile_turns(MLD, "mld", false)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_speeds_ch_old_api" {
  test_tile_speeds(CH, "ch", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_speeds_ch_new_api" {
  test_tile_speeds(CH, "ch", false)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_speeds_mld_old_api" {
  test_tile_speeds(MLD, "mld", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_speeds_mld_new_api" {
  test_tile_speeds(MLD, "mld", false)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_node_ch_old_api" {
  test_tile_node(CH, "ch", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_node_ch_new_api" {
  test_tile_node(CH, "ch", false)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_node_mld_old_api" {
  test_tile_node(MLD, "mld", true)
}

///|
test "unit_tests/library/tile.cpp::tile/test_tile_node_mld_new_api" {
  test_tile_node(MLD, "mld", false)
}
