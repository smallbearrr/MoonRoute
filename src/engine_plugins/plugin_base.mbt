// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/plugin_base.hpp

///|
/// Configuration and shared operations for routing plugins.
pub struct BasePlugin {
  default_radius : Double?
}

///|
pub fn BasePlugin::new(default_radius? : Double) -> BasePlugin {
  { default_radius, }
}

///|
pub fn BasePlugin::check_all_coordinates(
  _self : BasePlugin,
  coordinates : ArrayView[@geo.Coordinate],
) -> Bool {
  coordinates.all(coordinate => coordinate.is_valid())
}

///|
pub fn[Algorithms : @routing.RoutingAlgorithmsInterface] BasePlugin::check_algorithms(
  self : BasePlugin,
  parameters : @engine_api.BaseParameters,
  algorithms : Algorithms,
  result : @ref.Ref[@engine_api.ResultT],
) -> Bool {
  if algorithms.is_valid() {
    return true
  }
  if !algorithms.has_exclude_flags() && !parameters.exclude.is_empty() {
    ignore(
      self.error(
        "NotImplemented", "This algorithm does not support exclude flags.", result,
      ),
    )
    return false
  }
  if algorithms.has_exclude_flags() && !parameters.exclude.is_empty() {
    ignore(
      self.error(
        "InvalidValue", "Exclude flag combination is not supported.", result,
      ),
    )
    return false
  }
  // An invalid algorithm without an exclude request violates the caller's contract.
  false
}

///|
pub fn BasePlugin::error(
  _self : BasePlugin,
  code : String,
  message : String,
  result : @ref.Ref[@engine_api.ResultT],
) -> @base.Status {
  match result.val {
    JsonObject(object) => {
      object.values["code"] = @json.Value::String({ value: code, })
      object.values["message"] = @json.Value::String({ value: message, })
    }
    FlatBufferBuilder(builder) => {
      let error = @fbresult.create_error_direct(
        builder,
        nul_terminated_prefix(code),
        nul_terminated_prefix(message),
      )
      let response = @fbresult.FBResultBuilder::new(builder)
      response.add_error(true)
      response.add_code(error)
      @fbresult.finish_fbresult(builder, response.finish())
    }
    String(_) =>
      result.val = String(@utf8.encode("code=\{code} message=\{message}"))
  }
  @base.Status::Error
}

///|
fn nul_terminated_prefix(text : String) -> String {
  match text.find("\u0000") {
    Some(end) => text[:end].to_owned()
    None => text
  }
}

///|
pub fn BasePlugin::snap_phantom_nodes(
  _self : BasePlugin,
  alternatives : ArrayView[@engine_types.PhantomCandidateAlternatives],
) -> Array[@engine_types.PhantomNodeCandidates] {
  let no_alternatives = alternatives.all(pair => pair.1.is_empty())
  let use_nearest = no_alternatives ||
    alternatives[0].0.any(phantom => {
      phantom.component.is_tiny &&
      alternatives[1:].all(pair => {
        @engine_types.candidatesHaveComponent(pair.0, phantom.component.id)
      })
    })
  alternatives.map(fn(pair) {
    let candidates = if use_nearest || pair.1.is_empty() {
      pair.0
    } else {
      pair.1
    }
    // The selected candidates belong to the returned groups.
    candidates.map(phantom => { ..phantom, })
  })
}

///|
fn[T] parameter_at(values : Array[T], index : Int32, fallback : T) -> T {
  if values.is_empty() {
    fallback
  } else {
    values[index]
  }
}

///|
pub fn BasePlugin::get_phantom_nodes_in_range(
  _self : BasePlugin,
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : @engine_api.BaseParameters,
  radiuses : ArrayView[Double],
  use_all_edges~ : Bool = false,
) -> Array[Array[@engine_types.PhantomNodeWithDistance]] {
  // There is one explicit radius for each coordinate.
  parameters.coordinates.mapi(fn(i, coordinate) {
    facade.nearest_phantom_nodes_in_range(
      coordinate,
      radiuses[i],
      parameter_at(parameters.bearings, i, None),
      parameter_at(parameters.approaches, i, None).unwrap_or(UNRESTRICTED),
      use_all_edges,
    )
  })
}

///|
/// Queries each coordinate for a fixed maximum number of results.
pub fn BasePlugin::get_phantom_nodes(
  self : BasePlugin,
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : @engine_api.BaseParameters,
  number_of_results : Int32,
) -> Array[Array[@engine_types.PhantomNodeWithDistance]] {
  // The caller supplies valid parameters.
  parameters.coordinates.mapi(fn(i, coordinate) {
    facade.nearest_phantom_nodes(
      coordinate,
      number_of_results,
      parameter_at(parameters.radiuses, i, self.default_radius),
      parameter_at(parameters.bearings, i, None),
      parameter_at(parameters.approaches, i, None).unwrap_or(UNRESTRICTED),
    )
  })
}

///|
/// Queries nearest candidates and their alternatives from the large component.
pub fn BasePlugin::get_phantom_nodes_with_alternatives(
  self : BasePlugin,
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : @engine_api.BaseParameters,
) -> Array[@engine_types.PhantomCandidateAlternatives] {
  // The caller supplies valid parameters.
  let count = parameters.coordinates.length()
  let alternatives = Array::makei(count, _ => ([], []))
  let use_all_edges = parameters.snapping is Any
  for i, coordinate in parameters.coordinates {
    let approach = parameter_at(parameters.approaches, i, None).unwrap_or(
      UNRESTRICTED,
    )
    let role : @engine_area.ApproachRole = if i + 1 == count {
      Arrival
    } else if i == 0 {
      Departure
    } else {
      Via
    }
    if @engine_area.snap_inside_open_area(facade, coordinate, approach, role)
      is Some(candidates) {
      alternatives[i] = (candidates, [])
      continue
    }
    let pair = facade.nearest_candidates_with_alternative_from_big_component(
      coordinate,
      parameter_at(parameters.radiuses, i, self.default_radius),
      parameter_at(parameters.bearings, i, None),
      approach,
      use_all_edges,
    )
    alternatives[i] = pair
    if pair.0.is_empty() {
      // Signal failure by shortening the result. The first mismatch identifies the coordinate.
      ignore(alternatives.pop())
      break
    }
  }
  alternatives
}

///|
pub fn BasePlugin::missing_phantom_error_message(
  _self : BasePlugin,
  alternatives : ArrayView[@engine_types.PhantomCandidateAlternatives],
  coordinates : ArrayView[@geo.Coordinate],
) -> String {
  // The alternatives list is shorter than the coordinate list after a failed lookup.
  let compared_count = alternatives.length().min(coordinates.length())
  let missing_index = for i in 0..<compared_count {
    if !alternatives[i].0.any(phantom => {
        phantom.input_location == coordinates[i]
      }) {
      break i
    }
  } nobreak {
    compared_count
  }
  "Could not find a matching segment for coordinate \{missing_index}"
}
