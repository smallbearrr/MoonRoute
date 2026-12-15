// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/plugins/table.hpp, src/engine/plugins/table.cpp

///|
pub struct TablePlugin {
  base : BasePlugin
  max_locations_distance_table : Int32
}

///|
pub fn TablePlugin::new(
  max_locations_distance_table : Int32,
  default_radius? : Double,
) -> TablePlugin {
  { base: BasePlugin::new(default_radius?), max_locations_distance_table, }
}

///|
pub fn[Algorithms : @routing.RoutingAlgorithmsInterface] TablePlugin::handle_request(
  self : TablePlugin,
  algorithms : Algorithms,
  params : @engine_api.TableParameters,
  result : @ref.Ref[@engine_api.ResultT],
) -> @base.Status raise {
  if !algorithms.has_many_to_many_search() {
    return self.base.error(
      "NotImplemented", "Many to many search is not implemented for the chosen search algorithm.",
      result,
    )
  }
  @base.assertion(params.is_valid(), "Invalid table parameters")
  let coordinates = params.base.coordinates
  if !self.base.check_all_coordinates(coordinates) {
    return self.base.error("InvalidOptions", "Coordinates are invalid", result)
  }
  let bearings = params.base.bearings
  if !bearings.is_empty() && coordinates.length() != bearings.length() {
    return self.base.error(
      "InvalidOptions", "Number of bearings does not match number of coordinates",
      result,
    )
  }
  let rows = if params.sources.is_empty() {
    coordinates.length()
  } else {
    params.sources.length()
  }
  let columns = if params.destinations.is_empty() {
    coordinates.length()
  } else {
    params.destinations.length()
  }
  let limit = self.max_locations_distance_table.to_int64()
  if limit > 0L && rows.to_int64() * columns.to_int64() > limit * limit {
    return self.base.error("TooBig", "Too many table coordinates", result)
  }
  if !self.base.check_algorithms(params.base, algorithms, result) {
    return Error
  }
  let facade = algorithms.get_facade()
  let phantom_nodes = self.base.get_phantom_nodes_with_alternatives(
    facade,
    params.base,
  )
  if phantom_nodes.length() != coordinates.length() {
    return self.base.error(
      "NoSegment",
      self.base.missing_phantom_error_message(phantom_nodes, coordinates),
      result,
    )
  }
  let snapped_phantoms = self.base.snap_phantom_nodes(phantom_nodes)
  let request_distance = params.annotations.intersects(Distance)
  let request_duration = params.annotations.intersects(Duration)
  let (durations, distances) = algorithms.many_to_many_search(
    snapped_phantoms,
    params.sources,
    params.destinations,
    request_distance,
  )
  if (request_duration && durations.is_empty()) ||
    (request_distance && distances.is_empty()) {
    return self.base.error("NoTable", "No table found", result)
  }
  @engine_area.use_geodesic_in_table(
    facade,
    coordinates,
    params.sources,
    params.destinations,
    durations,
    distances,
  )
  let estimated_pairs : Array[@engine_api.TableCellRef] = []
  let invalid_speed = @base.from_alias(@base.invalid_fallback_speed).to_double()
  if params.fallback_speed != invalid_speed || params.scale_factor != 1.0 {
    let maximum = @base.from_alias(@base.maximal_edge_duration)
    for row in 0..<rows {
      for column in 0..<columns {
        let index = row * columns + column
        let mut duration = @base.from_alias(durations[index])
        if params.fallback_speed != invalid_speed &&
          params.fallback_speed > 0.0 &&
          duration == maximum {
          let source = snapped_phantoms[parameter_at(params.sources, row, row)]
          let target = snapped_phantoms[parameter_at(
              params.destinations,
              column,
              column,
            )]
          let location = if params.fallback_coordinate_type is Input {
            @engine_types.candidatesInputLocation
          } else {
            @engine_types.candidatesSnappedLocation
          }
          let estimate = @geo.great_circle_distance(
            location(source),
            location(target),
          )
          duration = (estimate / params.fallback_speed).to_int()
          durations[index] = @base.to_alias(duration)
          if !distances.is_empty() {
            distances[index] = @base.to_alias(
              @float.Float::from_double(estimate),
            )
          }
          estimated_pairs.push(@engine_api.TableCellRef::new(row, column))
        }
        if params.scale_factor > 0.0 &&
          params.scale_factor != 1.0 &&
          duration != maximum &&
          duration != 0 {
          let scaled = if params.scale_factor >=
            (maximum / duration).to_double() {
            maximum - 1
          } else {
            round_half_away_from_zero(
              duration.to_double() * params.scale_factor,
            ).to_int()
          }
          durations[index] = @base.to_alias(scaled)
        }
      }
    }
  }
  @engine_api.TableAPI::new(facade, params).make_response(
    (durations[:], distances[:]),
    snapped_phantoms,
    estimated_pairs,
    result.val,
  )
  Ok
}

///|
fn round_half_away_from_zero(value : Double) -> Double {
  let magnitude = value.abs()
  let whole = magnitude.floor()
  let rounded = if magnitude - whole >= 0.5 { whole + 1.0 } else { whole }
  if value < 0.0 {
    -rounded
  } else {
    rounded
  }
}
