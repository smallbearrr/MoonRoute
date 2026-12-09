// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/geojson_validation.hpp

///|
pub fn validate_coordinate(coordinate : Json) -> Unit raise @base.Exception {
  guard coordinate is Array(values) else {
    raise @base.exception("Feature geometry has a non-array coordinate.")
  }
  // The logical length of a parsed coordinate is independent of buffer growth.
  guard values.length() == 2 else {
    raise @base.exception(
      "Feature geometry has a malformed coordinate with more than 2 values.",
    )
  }
  for value in values {
    guard value is Number(_) else {
      raise @base.exception("Feature geometry has a non-number coordinate.")
    }
  }
}

///|
pub fn validate_feature(feature : Json) -> Unit raise @base.Exception {
  guard feature is Object(members) else {
    raise @base.exception("Feature is missing type member.")
  }
  match members.get("type") {
    None => raise @base.exception("Feature is missing type member.")
    Some(String(_)) => ()
    Some(_) => raise @base.exception("Feature has non-string type member.")
  }
  match members.get("properties") {
    None => raise @base.exception("Feature is missing properties member.")
    Some(Object(_)) => ()
    Some(_) =>
      raise @base.exception("Feature has non-object properties member.")
  }
  let geometry = match members.get("geometry") {
    None => raise @base.exception("Feature is missing geometry member.")
    Some(Object(geometry)) => geometry
    Some(_) => raise @base.exception("Feature non-object geometry member.")
  }
  let kind = match geometry.get("type") {
    None => raise @base.exception("Feature geometry is missing type member.")
    Some(String(kind)) => kind
    Some(_) =>
      raise @base.exception("Feature geometry has non-string type member.")
  }
  let coordinates = match geometry.get("coordinates") {
    None =>
      raise @base.exception("Feature geometry is missing coordinates member.")
    Some(Array(coordinates)) => coordinates
    Some(_) =>
      raise @base.exception(
        "Feature geometry has a non-array coordinates member.",
      )
  }
  guard coordinates is [first, ..] else {
    raise @base.exception("Feature geometry coordinates member is empty.")
  }
  if kind == "polygon" || kind == "Polygon" {
    guard first is Array([Array(_), ..]) else {
      raise @base.exception("Polygon geometry missing outer ring")
    }
  }
}
