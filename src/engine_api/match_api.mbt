// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/match_api.hpp

///|
pub(all) struct MatchingIndex {
  sub_matching_index : UInt32
  point_index : UInt32
}

///|
pub fn MatchingIndex::new(
  sub_matching_index : UInt32,
  point_index : UInt32,
) -> MatchingIndex {
  { sub_matching_index, point_index, }
}

///|
pub fn MatchingIndex::not_matched(self : MatchingIndex) -> Bool {
  self.sub_matching_index == 0xFFFF_FFFFU && self.point_index == 0xFFFF_FFFFU
}

///|
pub struct MatchAPI {
  priv route_api : RouteAPI
  priv parameters : MatchParameters
  priv tidy_result : Result
}

///|
pub fn MatchAPI::new(
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : MatchParameters,
  tidy_result : Result,
) -> MatchAPI {
  {
    route_api: RouteAPI::new(facade, parameters.route),
    parameters,
    tidy_result,
  }
}

///|
/// Returns the inherited route API for callers that need the base response interface.
pub fn MatchAPI::as_route_api(self : MatchAPI) -> RouteAPI {
  self.route_api
}

///|
pub fn MatchAPI::make_response(
  self : MatchAPI,
  sub_matchings : ArrayView[@map_matching.SubMatching],
  sub_routes : ArrayView[@engine_types.InternalRouteResult],
  response : ResultT,
) -> Unit raise {
  match response {
    FlatBufferBuilder(builder) =>
      self.make_response_flatbuffers(sub_matchings, sub_routes, builder)
    JsonObject(object) =>
      self.make_response_json(sub_matchings, sub_routes, object)
    String(_) =>
      raise @base.Exception("Match response requires JSON or FlatBuffers")
  }
}

///|
pub fn MatchAPI::make_response_flatbuffers(
  self : MatchAPI,
  sub_matchings : ArrayView[@map_matching.SubMatching],
  sub_routes : ArrayView[@engine_types.InternalRouteResult],
  builder : @flatbuffers.Builder,
) -> Unit raise {
  let timestamp = self.route_api.data_facade().get_timestamp()
  let data_version : @flatbuffers.Offset? = if timestamp.is_empty() {
    None
  } else {
    Some(builder.create_string(timestamp))
  }
  let result = self.route_api.make_fb_response(sub_routes, builder, () => {
    self.make_tracepoints_flatbuffers(builder, sub_matchings)
  })
  if data_version is Some(offset) {
    result.add_data_version(offset)
  }
  @fbresult.finish_fbresult(builder, result.finish())
}

///|
pub fn MatchAPI::make_response_json(
  self : MatchAPI,
  sub_matchings : ArrayView[@map_matching.SubMatching],
  sub_routes : ArrayView[@engine_types.InternalRouteResult],
  response : @json.Object,
) -> Unit raise {
  let routes : Array[@json.Value] = []
  for index, matching in sub_matchings {
    let route = self.route_api.make_route(sub_routes[index])
    route.values.set(
      "confidence",
      @json.Value::Number({ value: matching.confidence, }),
    )
    routes.push(@json.Value::Object(route))
  }
  if !self.parameters.route.base.skip_waypoints {
    ignore(
      response.values.get_or_init("tracepoints", () => {
        @json.Value::Array(self.make_tracepoints_json(sub_matchings))
      }),
    )
  }
  ignore(
    response.values.get_or_init("matchings", () => {
      @json.Value::Array({ values: routes, })
    }),
  )
  ignore(
    response.values.get_or_init("code", () => {
      @json.Value::String({ value: "Ok", })
    }),
  )
  let timestamp = self.route_api.data_facade().get_timestamp()
  if !timestamp.is_empty() {
    ignore(
      response.values.get_or_init("data_version", () => {
        @json.Value::String({ value: timestamp, })
      }),
    )
  }
}

///|
pub fn MatchAPI::make_matching_indices(
  self : MatchAPI,
  sub_matchings : ArrayView[@map_matching.SubMatching],
) -> Array[MatchingIndex] {
  let indices = Array::make(
    self.parameters.route.base.coordinates.length(),
    MatchingIndex::new(0xFFFF_FFFFU, 0xFFFF_FFFFU),
  )
  for matching_index, matching in sub_matchings {
    for point_index, tidied_index in matching.indices {
      let trace_index = self.tidy_result.tidied_to_original[tidied_index.to_int()]
      indices[trace_index] = MatchingIndex::new(
        matching_index.to_uint(),
        point_index.to_uint(),
      )
    }
  }
  indices
}

///|
pub fn MatchAPI::make_tracepoints_json(
  self : MatchAPI,
  sub_matchings : ArrayView[@map_matching.SubMatching],
) -> @json.JsonArray raise {
  let trace_indices = self.make_matching_indices(sub_matchings)
  let mut was_waypoint_index = 0U
  let values = Array::makei(self.parameters.route.base.coordinates.length(), fn(
    index,
  ) raise {
    let matching_index = trace_indices[index]
    if self.tidy_result.can_be_removed[index] || matching_index.not_matched() {
      @json.Value::Null(@json.Null::{ })
    } else {
      let matching = sub_matchings[matching_index.sub_matching_index.to_int()]
      let phantom = matching.nodes[matching_index.point_index.to_int()]
      let waypoint = self.route_api.as_base().make_waypoint([phantom])
      waypoint.values.set(
        "matchings_index",
        @json.Value::Number({
          value: matching_index.sub_matching_index.to_double(),
        }),
      )
      waypoint.values.set(
        "waypoint_index",
        @json.Value::Number({ value: matching_index.point_index.to_double(), }),
      )
      waypoint.values.set(
        "alternatives_count",
        @json.Value::Number({
          value: matching.alternatives_count[matching_index.point_index.to_int()].to_double(),
        }),
      )
      if !self.parameters.route.waypoints.is_empty() {
        if self.tidy_result.was_waypoint[index] {
          waypoint.values.set(
            "waypoint_index",
            @json.Value::Number({ value: was_waypoint_index.to_double(), }),
          )
          was_waypoint_index = was_waypoint_index + 1U
        } else {
          waypoint.values.set(
            "waypoint_index",
            @json.Value::Null(@json.Null::{ }),
          )
        }
      }
      @json.Value::Object(waypoint)
    }
  })
  { values, }
}

///|
pub fn MatchAPI::make_tracepoints_flatbuffers(
  self : MatchAPI,
  builder : @flatbuffers.Builder,
  sub_matchings : ArrayView[@map_matching.SubMatching],
) -> @flatbuffers.Offset raise {
  let trace_indices = self.make_matching_indices(sub_matchings)
  let mut was_waypoint_index = 0U
  let values = Array::makei(self.parameters.route.base.coordinates.length(), fn(
    index,
  ) raise {
    let matching_index = trace_indices[index]
    if self.tidy_result.can_be_removed[index] || matching_index.not_matched() {
      @fbresult.WaypointBuilder::new(builder).finish()
    } else {
      let matching = sub_matchings[matching_index.sub_matching_index.to_int()]
      let phantom = matching.nodes[matching_index.point_index.to_int()]
      let waypoint = self.route_api
        .as_base()
        .make_waypoint_flatbuffers(builder, [phantom])
      waypoint.add_matchings_index(matching_index.sub_matching_index)
      waypoint.add_alternatives_count(
        matching.alternatives_count[matching_index.point_index.to_int()],
      )
      if !self.parameters.route.waypoints.is_empty() {
        if self.tidy_result.was_waypoint[index] {
          waypoint.add_waypoint_index(was_waypoint_index)
          was_waypoint_index = was_waypoint_index + 1U
        }
      } else {
        waypoint.add_waypoint_index(matching_index.point_index)
      }
      waypoint.finish()
    }
  })
  builder.create_vector_offsets(values)
}
