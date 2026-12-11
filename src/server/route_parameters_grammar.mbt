// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/route_parameters_grammar.hpp

///|
pub using @engine_api {type RouteAnnotationsType}

///|
pub fn geometries_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.GeometriesType? {
  if take_literal(input, position, b"geojson") {
    Some(GeoJSON)
  } else if take_literal(input, position, b"polyline6") {
    Some(Polyline6)
  } else if take_literal(input, position, b"polyline") {
    Some(Polyline)
  } else {
    None
  }
}

///|
pub fn overview_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.OverviewType? {
  if take_literal(input, position, b"simplified") {
    Some(Simplified)
  } else if take_literal(input, position, b"full") {
    Some(Full)
  } else if take_literal(input, position, b"false") {
    Some(False)
  } else if take_literal(input, position, b"by_legs") {
    Some(ByLegs)
  } else {
    None
  }
}

///|
pub fn annotations_type(
  input : BytesView,
  position : Ref[Int32],
) -> RouteAnnotationsType? {
  if take_literal(input, position, b"duration") {
    Some(Duration)
  } else if take_literal(input, position, b"nodes") {
    Some(Nodes)
  } else if take_literal(input, position, b"distance") {
    Some(Distance)
  } else if take_literal(input, position, b"weight") {
    Some(Weight)
  } else if take_literal(input, position, b"datasources") {
    Some(Datasources)
  } else if take_literal(input, position, b"speed") {
    Some(Speed)
  } else {
    None
  }
}

///|
pub fn alternatives_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"alternatives=") else { return false }
  let count = match parse_unsigned(input, position, 0xffffffffU) {
    Some(count) => count
    None => if parse_bool(input, position) { 1U } else { 0U }
  }
  params.number_of_alternatives = count
  params.alternatives = count > 0U
  true
}

///|
pub fn continue_straight_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"continue_straight=") else {
    return false
  }
  if !take_literal(input, position, b"default") {
    params.continue_straight = Some(parse_bool(input, position))
  }
  true
}

///|
pub fn route_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  alternatives_rule(input, position, params) ||
  continue_straight_rule(input, position, params)
}

///|
pub fn steps_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"steps=") else { return false }
  params.steps = parse_bool(input, position)
  true
}

///|
pub fn geometries_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"geometries=") else { return false }
  guard geometries_type(input, position) is Some(geometries) else {
    raise @base.exception("expected geometry type")
  }
  params.geometries = geometries
  true
}

///|
pub fn overview_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"overview=") else { return false }
  guard overview_type(input, position) is Some(overview) else {
    raise @base.exception("expected overview type")
  }
  params.overview = overview
  true
}

///|
pub fn add_annotation(
  params : @engine_api.RouteParameters,
  annotation : RouteAnnotationsType,
) -> Unit {
  params.annotations_type = params.annotations_type | annotation
  params.annotations = params.annotations_type != RouteAnnotationsType::None
}

///|
pub fn annotations_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"annotations=") else { return false }
  if take_literal(input, position, b"true") {
    add_annotation(params, All)
  } else if take_literal(input, position, b"false") {
    add_annotation(params, None)
  } else {
    let annotations = []
    guard parse_separated(input, position, b',', annotations, () => {
      annotations_type(input, position)
    }) else {
      raise @base.exception("expected route annotation")
    }
    for annotation in annotations {
      add_annotation(params, annotation)
    }
  }
  true
}

///|
pub fn waypoints_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"waypoints=") else { return false }
  guard parse_indices(input, position) is Some(waypoints) else {
    raise @base.exception("expected waypoint index")
  }
  params.waypoints = waypoints
  true
}

///|
pub fn route_options(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  base_options(input, position, params.base) ||
  waypoints_rule(input, position, params) ||
  steps_rule(input, position, params) ||
  geometries_rule(input, position, params) ||
  overview_rule(input, position, params) ||
  annotations_rule(input, position, params)
}

///|
pub fn route_root_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.RouteParameters,
) -> Bool raise @base.Exception {
  parse_parameter_query(input, position, params.base, () => {
    route_rule(input, position, params) ||
    route_options(input, position, params)
  })
}
