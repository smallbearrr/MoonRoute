// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/geojson_debug_policy_toolkit.hpp

///|
pub(all) enum GeojsonStyleSize {
  Tiny
  Small
  Medium
  Large
  ExtraLarge
  NumStyles
}

///|
pub(all) enum GeojsonStyleColors {
  Red
  Purple
  Blue
  Green
  Yellow
  Cyan
  Brown
  Pink
  NumColors
}

///|
pub(all) struct CoordinateToJsonArray {}

///|
pub fn CoordinateToJsonArray::new() -> CoordinateToJsonArray {
  CoordinateToJsonArray::{ }
}

///|
pub fn CoordinateToJsonArray::convert(
  _self : CoordinateToJsonArray,
  coordinate : @geo.Coordinate,
) -> @json.Value {
  @json.Value::Array(@json.JsonArray::{
    values: [
      @json.Value::Number(@json.Number::{
        value: @geo.to_floating_longitude(coordinate.lon).0,
      }),
      @json.Value::Number(@json.Number::{
        value: @geo.to_floating_latitude(coordinate.lat).0,
      }),
    ],
  })
}

///|
pub(all) struct NodeIdToCoordinate {
  node_coordinates : ArrayView[@geo.Coordinate]
}

///|
pub fn NodeIdToCoordinate::new(
  node_coordinates : ArrayView[@geo.Coordinate],
) -> NodeIdToCoordinate {
  { node_coordinates, }
}

///|
pub fn NodeIdToCoordinate::convert(
  self : NodeIdToCoordinate,
  nid : @base.NodeID,
) -> @json.Value {
  CoordinateToJsonArray::new().convert(self.node_coordinates[nid.to_int()])
}

///|
pub fn make_style(
  size_type : GeojsonStyleSize,
  predefined_color : GeojsonStyleColors,
) -> @json.Object {
  let color = match predefined_color {
    Red => "#FF4848"
    Purple => "#800080"
    Blue => "#5757FF"
    Green => "#1FCB4A"
    Yellow => "#FFE920"
    Cyan => "#29AFD6"
    Brown => "#B05F3C"
    Pink => "#FE67EB"
    NumColors => ""
  }
  let size = match size_type {
    Tiny => 2.0
    Small => 3.5
    Medium => 5.0
    Large => 6.5
    ExtraLarge => 8.0
    NumStyles => 0.0
  }
  let values : Map[String, @json.Value] = Map([])
  values["stroke"] = json_string(color)
  values["circle-color"] = json_string(color)
  values["line-width"] = json_number(size)
  values["circle-radius"] = json_number(size)
  @json.Object::{ values, }
}

///|
pub fn make_feature(
  feature_type : String,
  coordinates : @json.JsonArray,
  properties? : @json.Object,
) -> @json.Object {
  let feature_properties = match properties {
    Some(properties) =>
      match @json.Value::deep_copy(@json.Value::Object(properties)) {
        @json.Value::Object(copy) => copy
        _ => @json.Object::{ values: Map([]), }
      }
    None => @json.Object::{ values: Map([]), }
  }
  let geometry_values : Map[String, @json.Value] = Map([])
  geometry_values["type"] = json_string(feature_type)
  geometry_values["properties"] = json_object(@json.Object::{ values: Map([]), })
  let copied_coordinates = match
    @json.Value::deep_copy(@json.Value::Array(coordinates)) {
    @json.Value::Array(copy) => copy
    _ => abort("Deep-copying a JSON array changed its type.")
  }
  geometry_values["coordinates"] = @json.Value::Array(copied_coordinates)
  let values : Map[String, @json.Value] = Map([])
  values["type"] = json_string("Feature")
  values["properties"] = json_object(feature_properties)
  values["geometry"] = json_object(@json.Object::{ values: geometry_values, })
  @json.Object::{ values, }
}

///|
pub fn make_json_array(
  input_coordinates : ArrayView[@geo.Coordinate],
) -> @json.JsonArray {
  let coordinates : Array[@json.Value] = []
  let converter = CoordinateToJsonArray::new()
  for coordinate in input_coordinates {
    coordinates.push(converter.convert(coordinate))
  }
  @json.JsonArray::{ values: coordinates, }
}

///|
fn json_string(value : String) -> @json.Value {
  @json.Value::String(@json.JsonString::{ value, })
}

///|
fn json_number(value : Double) -> @json.Value {
  @json.Value::Number(@json.Number::{ value, })
}

///|
fn json_object(value : @json.Object) -> @json.Value {
  @json.Value::Object(value)
}
