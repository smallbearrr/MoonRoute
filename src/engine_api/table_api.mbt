// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/table_api.hpp

///|
pub(all) struct TableCellRef {
  row : Int32
  column : Int32
}

///|
pub fn TableCellRef::new(row : Int32, column : Int32) -> TableCellRef {
  { row, column, }
}

///|
pub struct TableAPI {
  priv base : BaseAPI
  priv parameters : TableParameters
}

///|
pub fn TableAPI::new(
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : TableParameters,
) -> TableAPI {
  { base: BaseAPI::new(facade, parameters.base), parameters, }
}

///|
/// Returns the base API for operations shared across services.
pub fn TableAPI::as_base(self : TableAPI) -> BaseAPI {
  self.base
}

///|
pub fn TableAPI::make_response(
  self : TableAPI,
  tables : (ArrayView[@base.EdgeDuration], ArrayView[@base.EdgeDistance]),
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  fallback_speed_cells : ArrayView[TableCellRef],
  response : ResultT,
) -> Unit raise {
  match response {
    FlatBufferBuilder(builder) =>
      self.make_response_flatbuffers(
        tables, candidates, fallback_speed_cells, builder,
      )
    JsonObject(object) =>
      self.make_response_json(tables, candidates, fallback_speed_cells, object)
    String(_) =>
      raise @base.Exception("Table response requires JSON or FlatBuffers")
  }
}

///|
fn table_axis_size(
  indices : ArrayView[Int32],
  candidate_count : Int32,
) -> Int32 {
  if indices.is_empty() {
    candidate_count
  } else {
    indices.length()
  }
}

///|
fn[T] map_table_waypoints(
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  indices : ArrayView[Int32],
  make_waypoint : (@engine_types.PhantomNodeCandidates) -> T raise?,
) -> Array[T] raise? {
  if indices.is_empty() {
    // All coordinates are selected when the index list is empty.
    candidates.map(make_waypoint)
  } else {
    indices.map(index => make_waypoint(candidates[index]))
  }
}

///|
fn table_duration_seconds(duration : @base.EdgeDuration) -> Double? {
  if duration == @base.maximal_edge_duration {
    None
  } else {
    Some(duration.value().to_double() / 10.0)
  }
}

///|
fn rounded_table_distance(distance : @base.EdgeDistance) -> Double? {
  if distance == @base.invalid_edge_distance {
    None
  } else {
    Some(round_half_away_from_zero(distance.value().to_double() * 10.0) / 10.0)
  }
}

///|
fn TableAPI::uses_fallback_speed(self : TableAPI) -> Bool {
  let speed = self.parameters.fallback_speed
  speed != @base.invalid_fallback_speed.value().to_double() && speed > 0.0
}

///|
pub fn TableAPI::make_response_flatbuffers(
  self : TableAPI,
  tables : (ArrayView[@base.EdgeDuration], ArrayView[@base.EdgeDistance]),
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  fallback_speed_cells : ArrayView[TableCellRef],
  builder : @flatbuffers.Builder,
) -> Unit raise {
  let params = self.parameters
  let rows = table_axis_size(params.sources, candidates.length())
  let cols = table_axis_size(params.destinations, candidates.length())
  let timestamp = self.base.facade.get_timestamp()
  let data_version : @flatbuffers.Offset? = if timestamp.is_empty() {
    None
  } else {
    Some(builder.create_string(timestamp))
  }

  let (sources, destinations) : (@flatbuffers.Offset?, @flatbuffers.Offset?) = if params.base.skip_waypoints {
    (None, None)
  } else {
    let make_waypoint = fn(group : @engine_types.PhantomNodeCandidates) raise {
      self.base.make_waypoint_flatbuffers(builder, group).finish()
    }
    let sources = builder.create_vector_offsets(
      map_table_waypoints(candidates, params.sources, make_waypoint),
    )
    let destinations = builder.create_vector_offsets(
      map_table_waypoints(candidates, params.destinations, make_waypoint),
    )
    (Some(sources), Some(destinations))
  }

  let (duration_values, distance_values) = tables
  let durations = if params.annotations.intersects(
      TableAnnotationsType::Duration,
    ) {
    Some(
      builder.create_vector_f32(
        duration_values.map(duration => {
          Float::from_double(table_duration_seconds(duration).unwrap_or(0.0))
        }),
      ),
    )
  } else {
    None
  }
  let distances = if params.annotations.intersects(
      TableAnnotationsType::Distance,
    ) {
    Some(
      builder.create_vector_f32(
        distance_values.map(distance => {
          Float::from_double(rounded_table_distance(distance).unwrap_or(0.0))
        }),
      ),
    )
  } else {
    None
  }
  let speed_cells = if self.uses_fallback_speed() {
    let cells = Array(capacity=fallback_speed_cells.length() * 2)
    for cell in fallback_speed_cells {
      cells.push(cell.row.reinterpret_as_uint())
      cells.push(cell.column.reinterpret_as_uint())
    }
    Some(builder.create_vector_u32(cells))
  } else {
    None
  }

  let table = @fbresult.TableResultBuilder::new(builder)
  if destinations is Some(offset) {
    table.add_destinations(offset)
  }
  table.add_rows(rows.to_uint16())
  table.add_cols(cols.to_uint16())
  if durations is Some(offset) {
    table.add_durations(offset)
  }
  if distances is Some(offset) {
    table.add_distances(offset)
  }
  if speed_cells is Some(offset) {
    table.add_fallback_speed_cells(offset)
  }
  let table_offset = table.finish()

  let result = @fbresult.FBResultBuilder::new(builder)
  if data_version is Some(offset) {
    result.add_data_version(offset)
  }
  result.add_table(table_offset)
  if sources is Some(offset) {
    result.add_waypoints(offset)
  }
  builder.finish(result.finish())
}

///|
pub fn TableAPI::make_response_json(
  self : TableAPI,
  tables : (ArrayView[@base.EdgeDuration], ArrayView[@base.EdgeDistance]),
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  fallback_speed_cells : ArrayView[TableCellRef],
  response : @json.Object,
) -> Unit raise {
  let params = self.parameters
  let rows = table_axis_size(params.sources, candidates.length())
  let cols = table_axis_size(params.destinations, candidates.length())
  if !params.base.skip_waypoints {
    let make_waypoint = fn(group : @engine_types.PhantomNodeCandidates) raise {
      @json.Value::Object(self.base.make_waypoint(group))
    }
    let sources = map_table_waypoints(candidates, params.sources, make_waypoint)
    insert_json_field(
      response,
      "sources",
      @json.Value::Array({ values: sources, }),
    )
    let destinations = map_table_waypoints(
      candidates,
      params.destinations,
      make_waypoint,
    )
    insert_json_field(
      response,
      "destinations",
      @json.Value::Array({ values: destinations, }),
    )
  }

  let (durations, distances) = tables
  if params.annotations.intersects(TableAnnotationsType::Duration) {
    insert_json_field(
      response,
      "durations",
      json_table(durations, rows, cols, table_duration_seconds),
    )
  }
  if params.annotations.intersects(TableAnnotationsType::Distance) {
    insert_json_field(
      response,
      "distances",
      json_table(distances, rows, cols, rounded_table_distance),
    )
  }
  if self.uses_fallback_speed() {
    let values = fallback_speed_cells.map(cell => {
      @json.Value::Array({
        values: [
          @json.Value::Number({ value: cell.row.to_double(), }),
          @json.Value::Number({ value: cell.column.to_double(), }),
        ],
      })
    })
    insert_json_field(
      response,
      "fallback_speed_cells",
      @json.Value::Array({ values, }),
    )
  }
  finish_json_response(self.base, response)
}

///|
fn[T] json_table(
  values : ArrayView[T],
  rows : Int32,
  cols : Int32,
  to_number : (T) -> Double?,
) -> @json.Value {
  let matrix = Array::makei(rows, row => {
    let start = row * cols
    let values = Array::makei(cols, col => {
      match to_number(values[start + col]) {
        Some(value) => @json.Value::Number({ value, })
        None => @json.Value::Null(@json.Null::{ })
      }
    })
    @json.Value::Array({ values, })
  })
  @json.Value::Array({ values: matrix, })
}
