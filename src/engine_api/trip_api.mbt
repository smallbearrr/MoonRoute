// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/trip_api.hpp

///|
pub(all) struct TripIndex {
  sub_trip_index : UInt32
  point_index : UInt32
}

///|
pub fn TripIndex::new(
  sub_trip_index : UInt32,
  point_index : UInt32,
) -> TripIndex {
  { sub_trip_index, point_index, }
}

///|
pub fn TripIndex::not_used(self : TripIndex) -> Bool {
  self.sub_trip_index == 0xFFFF_FFFFU && self.point_index == 0xFFFF_FFFFU
}

///|
pub struct TripAPI {
  priv route_api : RouteAPI
  priv parameters : TripParameters
}

///|
pub fn TripAPI::new(
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : TripParameters,
) -> TripAPI {
  { route_api: RouteAPI::new(facade, parameters.route), parameters, }
}

///|
/// Returns the inherited route API for callers that need the base response interface.
pub fn TripAPI::as_route_api(self : TripAPI) -> RouteAPI {
  self.route_api
}

///|
pub fn TripAPI::make_response(
  self : TripAPI,
  sub_trips : ArrayView[Array[@base.NodeID]],
  sub_routes : ArrayView[@engine_types.InternalRouteResult],
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  response : ResultT,
) -> Unit raise {
  match response {
    FlatBufferBuilder(builder) =>
      self.make_response_flatbuffers(sub_trips, sub_routes, candidates, builder)
    JsonObject(object) =>
      self.make_response_json(sub_trips, sub_routes, candidates, object)
    String(_) =>
      raise @base.Exception("Trip response requires JSON or FlatBuffers")
  }
}

///|
pub fn TripAPI::make_response_flatbuffers(
  self : TripAPI,
  sub_trips : ArrayView[Array[@base.NodeID]],
  sub_routes : ArrayView[@engine_types.InternalRouteResult],
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  builder : @flatbuffers.Builder,
) -> Unit raise {
  let timestamp = self.route_api.data_facade().get_timestamp()
  let data_version : @flatbuffers.Offset? = if timestamp.is_empty() {
    None
  } else {
    Some(builder.create_string(timestamp))
  }
  let result = self.route_api.make_fb_response(sub_routes, builder, () => {
    self.make_waypoints_flatbuffers(builder, sub_trips, candidates)
  })
  if data_version is Some(offset) {
    result.add_data_version(offset)
  }
  @fbresult.finish_fbresult(builder, result.finish())
}

///|
pub fn TripAPI::make_response_json(
  self : TripAPI,
  sub_trips : ArrayView[Array[@base.NodeID]],
  sub_routes : ArrayView[@engine_types.InternalRouteResult],
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  response : @json.Object,
) -> Unit raise {
  let routes : Array[@json.Value] = []
  for index, _ in sub_trips {
    routes.push(
      @json.Value::Object(self.route_api.make_route(sub_routes[index])),
    )
  }
  if !self.parameters.route.base.skip_waypoints {
    ignore(
      response.values.get_or_init("waypoints", () => {
        @json.Value::Array(self.make_waypoints_json(sub_trips, candidates))
      }),
    )
  }
  ignore(
    response.values.get_or_init("trips", () => {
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
pub fn TripAPI::make_trip_indices(
  self : TripAPI,
  sub_trips : ArrayView[Array[@base.NodeID]],
) -> Array[TripIndex] {
  let indices = Array::make(
    self.parameters.route.base.coordinates.length(),
    TripIndex::new(0xFFFF_FFFFU, 0xFFFF_FFFFU),
  )
  for trip_index, trip in sub_trips {
    for point_index, input_index in trip {
      indices[input_index.to_int()] = TripIndex::new(
        trip_index.to_uint(),
        point_index.to_uint(),
      )
    }
  }
  indices
}

///|
pub fn TripAPI::make_waypoints_json(
  self : TripAPI,
  sub_trips : ArrayView[Array[@base.NodeID]],
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
) -> @json.JsonArray raise {
  let indices = self.make_trip_indices(sub_trips)
  let values = Array::makei(self.parameters.route.base.coordinates.length(), fn(
    index,
  ) raise {
    let trip_index = indices[index]
    let waypoint = self.route_api.as_base().make_waypoint(candidates[index])
    waypoint.values.set(
      "trips_index",
      @json.Value::Number({ value: trip_index.sub_trip_index.to_double(), }),
    )
    waypoint.values.set(
      "waypoint_index",
      @json.Value::Number({ value: trip_index.point_index.to_double(), }),
    )
    @json.Value::Object(waypoint)
  })
  { values, }
}

///|
pub fn TripAPI::make_waypoints_flatbuffers(
  self : TripAPI,
  builder : @flatbuffers.Builder,
  sub_trips : ArrayView[Array[@base.NodeID]],
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
) -> @flatbuffers.Offset raise {
  let indices = self.make_trip_indices(sub_trips)
  let values = Array::makei(self.parameters.route.base.coordinates.length(), fn(
    index,
  ) raise {
    let trip_index = indices[index]
    let waypoint = self.route_api
      .as_base()
      .make_waypoint_flatbuffers(builder, candidates[index])
    waypoint.add_waypoint_index(trip_index.point_index)
    waypoint.add_trips_index(trip_index.sub_trip_index)
    waypoint.finish()
  })
  builder.create_vector_offsets(values)
}
