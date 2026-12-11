// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/table_parameter_grammar.hpp

///|
pub using @engine_api {type TableAnnotationsType}

///|
pub type TableJsonPolicy = JsonPolicy

///|
pub fn annotations_sym(
  input : BytesView,
  position : Ref[Int32],
) -> TableAnnotationsType? {
  if take_literal(input, position, b"duration") {
    Some(Duration)
  } else if take_literal(input, position, b"distance") {
    Some(Distance)
  } else {
    None
  }
}

///|
pub fn fallback_coordinate_type(
  input : BytesView,
  position : Ref[Int32],
) -> @engine_api.FallbackCoordinateType? {
  if take_literal(input, position, b"input") {
    Some(Input)
  } else if take_literal(input, position, b"snapped") {
    Some(Snapped)
  } else {
    None
  }
}

///|
pub fn annotations_list(
  input : BytesView,
  position : Ref[Int32],
) -> TableAnnotationsType? {
  let annotations = []
  guard parse_separated(input, position, b',', annotations, () => {
    annotations_sym(input, position)
  }) else {
    return None
  }
  let mut mask = TableAnnotationsType::None
  for annotation in annotations {
    mask = mask | annotation
  }
  Some(mask)
}

///|
pub fn table_annotations_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"annotations=") else { return false }
  guard annotations_list(input, position) is Some(annotations) else {
    raise @base.exception("expected table annotation")
  }
  params.annotations = annotations
  true
}

///|
pub fn table_base_options(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  base_options(input, position, params.base) ||
  table_annotations_rule(input, position, params)
}

///|
pub fn sources_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"sources=") else { return false }
  if !take_literal(input, position, b"all") {
    guard parse_indices(input, position) is Some(sources) else {
      raise @base.exception("expected source index")
    }
    params.sources = sources
  }
  true
}

///|
pub fn destinations_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"destinations=") else { return false }
  if !take_literal(input, position, b"all") {
    guard parse_indices(input, position) is Some(destinations) else {
      raise @base.exception("expected destination index")
    }
    params.destinations = destinations
  }
  true
}

///|
pub fn fallback_speed_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"fallback_speed=") else { return false }
  guard json_double(input, position) is Some(speed) else {
    raise @base.exception("expected fallback speed")
  }
  params.fallback_speed = speed
  true
}

///|
pub fn scale_factor_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"scale_factor=") else { return false }
  guard json_double(input, position) is Some(scale) else {
    raise @base.exception("expected scale factor")
  }
  params.scale_factor = scale
  true
}

///|
pub fn fallback_coordinate_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  guard take_literal(input, position, b"fallback_coordinate=") else {
    return false
  }
  guard fallback_coordinate_type(input, position) is Some(coordinate_type) else {
    raise @base.exception("expected fallback coordinate type")
  }
  params.fallback_coordinate_type = coordinate_type
  true
}

///|
pub fn table_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  destinations_rule(input, position, params) ||
  sources_rule(input, position, params)
}

///|
pub fn table_root_rule(
  input : BytesView,
  position : Ref[Int32],
  params : @engine_api.TableParameters,
) -> Bool raise @base.Exception {
  parse_parameter_query(input, position, params.base, () => {
    table_rule(input, position, params) ||
    table_base_options(input, position, params) ||
    scale_factor_rule(input, position, params) ||
    fallback_speed_rule(input, position, params) ||
    fallback_coordinate_rule(input, position, params)
  })
}
