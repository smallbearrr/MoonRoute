// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/route_api.hpp

///|
pub struct RouteAPI {
  priv base : BaseAPI
  priv parameters : RouteParameters
}

///|
priv struct RouteResponseMetrics {
  mut overview_assemblies : Int32
  mut geometry_encodings : Int32
  mut json_geometry_builds : Int32
  mut geojson_vectors : Int32
}

///|
let route_response_metrics : @ref.Ref[RouteResponseMetrics?] = @ref.Ref(None)

///|
fn note_overview_assembly() -> Unit {
  if route_response_metrics.val is Some(metrics) {
    metrics.overview_assemblies += 1
  }
}

///|
fn note_geometry_encoding() -> Unit {
  if route_response_metrics.val is Some(metrics) {
    metrics.geometry_encodings += 1
  }
}

///|
fn note_json_geometry_build() -> Unit {
  if route_response_metrics.val is Some(metrics) {
    metrics.json_geometry_builds += 1
  }
}

///|
fn note_geojson_vector() -> Unit {
  if route_response_metrics.val is Some(metrics) {
    metrics.geojson_vectors += 1
  }
}

///|
pub fn RouteAPI::new(
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : RouteParameters,
) -> RouteAPI {
  { base: BaseAPI::new(facade, parameters.base), parameters, }
}

///|
/// Returns the shared API state for service-specific response builders.
pub fn RouteAPI::as_base(self : RouteAPI) -> BaseAPI {
  self.base
}

///|
/// Returns the data facade used to build service-specific responses.
pub fn RouteAPI::data_facade(
  self : RouteAPI,
) -> &@engine_datafacade.BaseDataFacade {
  self.base.facade
}

///|
/// Returns the route options inherited by service-specific response builders.
pub fn RouteAPI::route_parameters(self : RouteAPI) -> RouteParameters {
  self.parameters
}

///|
pub fn RouteAPI::make_response(
  self : RouteAPI,
  raw_routes : @engine_types.InternalManyRoutesResult,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  response : ResultT,
) -> Unit raise {
  match response {
    JsonObject(object) =>
      self.make_response_json(raw_routes, waypoint_candidates, object)
    FlatBufferBuilder(builder) =>
      self.make_response_flatbuffers(raw_routes, waypoint_candidates, builder)
    String(_) =>
      raise @base.Exception("Route response requires JSON or FlatBuffers")
  }
}

///|
pub fn RouteAPI::make_response_flatbuffers(
  self : RouteAPI,
  raw_routes : @engine_types.InternalManyRoutesResult,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  builder : @flatbuffers.Builder,
) -> Unit raise {
  let timestamp = self.base.facade.get_timestamp()
  let data_version : @flatbuffers.Offset? = if timestamp.is_empty() {
    None
  } else {
    Some(builder.create_string(timestamp))
  }
  let result = self.make_fb_response(raw_routes.routes[:], builder, () => {
    self.base.make_waypoints_flatbuffers(builder, waypoint_candidates)
  })
  if data_version is Some(offset) {
    result.add_data_version(offset)
  }
  @fbresult.finish_fbresult(builder, result.finish())
}

///|
/// Builds route tables for service responses that provide their own waypoint data.
pub fn RouteAPI::make_fb_response(
  self : RouteAPI,
  raw_routes : ArrayView[@engine_types.InternalRouteResult],
  builder : @flatbuffers.Builder,
  get_waypoints : () -> @flatbuffers.Offset raise,
) -> @fbresult.FBResultBuilder raise {
  let route_offsets : Array[@flatbuffers.Offset] = []
  for raw_route in raw_routes {
    if raw_route.is_valid() {
      let (legs, geometries) = self.make_legs(raw_route)
      let assembled = @engine_guidance.assembleRoute(legs[:])
      let leg_offsets : Array[@flatbuffers.Offset] = []
      for index, leg in legs {
        let geometry = geometries[index]
        let summary = fb_optional_string(builder, leg.summary)
        let step_offsets = leg.steps.map(step => {
          self.make_fb_step(builder, geometry, step)
        })
        let steps = builder.create_vector_offsets(step_offsets)
        let requested = self.requested_annotations()
        let annotations = if requested != RouteAnnotationsType::None {
          Some(self.make_fb_annotations(builder, geometry, requested))
        } else {
          None
        }
        let leg_geometry = if self.parameters.overview == OverviewType::ByLegs {
          Some(self.flatbuffer_geometry(builder, geometry.locations[:]))
        } else {
          None
        }
        let leg_builder = @fbresult.LegBuilder::new(builder)
        leg_builder.add_distance(leg.distance)
        leg_builder.add_duration(leg.duration)
        leg_builder.add_weight(leg.weight)
        if summary is Some(offset) {
          leg_builder.add_summary(offset)
        }
        leg_builder.add_steps(steps)
        if annotations is Some(offset) {
          leg_builder.add_annotations(offset)
        }
        if leg_geometry is Some((encoded, offset)) {
          if encoded {
            leg_builder.add_polyline(offset)
          } else {
            leg_builder.add_coordinates(offset)
          }
        }
        leg_offsets.push(leg_builder.finish())
      }
      let weight_name = builder.create_string(
        self.base.facade.get_weight_name(),
      )
      let legs_vector = builder.create_vector_offsets(leg_offsets)
      let route_geometry : (Bool, @flatbuffers.Offset)? = match
        self.parameters.overview {
        OverviewType::False | OverviewType::ByLegs => None
        OverviewType::Full | OverviewType::Simplified => {
          note_overview_assembly()
          let overview = @engine_guidance.assembleOverview(
            geometries[:],
            self.parameters.overview == OverviewType::Simplified,
          )
          Some(self.flatbuffer_geometry(builder, overview[:]))
        }
      }
      let route_builder = @fbresult.RouteObjectBuilder::new(builder)
      route_builder.add_distance(Float::from_double(assembled.distance))
      route_builder.add_duration(Float::from_double(assembled.duration))
      route_builder.add_weight(Float::from_double(assembled.weight))
      route_builder.add_weight_name(weight_name)
      route_builder.add_legs(legs_vector)
      if route_geometry is Some((encoded, offset)) {
        if encoded {
          route_builder.add_polyline(offset)
        } else {
          route_builder.add_coordinates(offset)
        }
      }
      route_offsets.push(route_builder.finish())
    }
  }
  let routes_vector = builder.create_vector_offsets(route_offsets)
  let waypoints : @flatbuffers.Offset? = if self.parameters.base.skip_waypoints {
    None
  } else {
    Some(get_waypoints())
  }
  let result = @fbresult.FBResultBuilder::new(builder)
  result.add_routes(routes_vector)
  if waypoints is Some(offset) {
    result.add_waypoints(offset)
  }
  result
}

///|
fn RouteAPI::requested_annotations(self : RouteAPI) -> RouteAnnotationsType {
  if self.parameters.annotations &&
    self.parameters.annotations_type == RouteAnnotationsType::None {
    RouteAnnotationsType::All
  } else {
    self.parameters.annotations_type
  }
}

///|
fn RouteAPI::make_fb_annotations(
  self : RouteAPI,
  builder : @flatbuffers.Builder,
  geometry : @engine_guidance.LegGeometry,
  requested : RouteAnnotationsType,
) -> @flatbuffers.Offset {
  let speed = if requested.intersects(RouteAnnotationsType::Speed) {
    let mut previous_speed = 0.0
    let speeds = geometry.annotations.map(annotation => {
      if annotation.duration < 1.1754943508222875e-38 {
        Float::from_double(previous_speed)
      } else {
        let speed = round_half_away_from_zero(
            annotation.distance / annotation.duration * 10.0,
          ) /
          10.0
        previous_speed = @json.clamp_float(speed)
        Float::from_double(previous_speed)
      }
    })
    Some(builder.create_vector_f32(speeds))
  } else {
    None
  }
  let duration = if requested.intersects(RouteAnnotationsType::Duration) {
    Some(
      builder.create_vector_u32(
        geometry.annotations.map(a => a.duration.to_uint()),
      ),
    )
  } else {
    None
  }
  let distance = if requested.intersects(RouteAnnotationsType::Distance) {
    Some(
      builder.create_vector_u32(
        geometry.annotations.map(a => a.distance.to_uint()),
      ),
    )
  } else {
    None
  }
  let weight = if requested.intersects(RouteAnnotationsType::Weight) {
    Some(
      builder.create_vector_u32(
        geometry.annotations.map(a => a.weight.to_uint()),
      ),
    )
  } else {
    None
  }
  let datasource_offsets = if requested.intersects(
      RouteAnnotationsType::Datasources,
    ) {
    let datasources = builder.create_vector_u32(
      geometry.annotations.map(a => a.datasource.to_int().reinterpret_as_uint()),
    )
    let names : Array[String] = []
    for index in 0..<255 {
      let name = self.base.facade.get_datasource_name(index.to_byte())
      if name.is_empty() {
        break
      }
      names.push(name)
    }
    let datasource_names = builder.create_vector_offsets(
      names.map(name => builder.create_string(name)),
    )
    let metadata = @fbresult.MetadataBuilder::new(builder)
    metadata.add_datasource_names(datasource_names)
    Some((datasources, metadata.finish()))
  } else {
    None
  }
  let nodes = if requested.intersects(RouteAnnotationsType::Nodes) {
    geometry.node_ids.map(id => {
      self.base.facade.get_osm_node_id_of_node(id).value()
    })
  } else {
    []
  }
  let node_vector = builder.create_vector_u64(nodes)
  let values = @fbresult.AnnotationBuilder::new(builder)
  if speed is Some(offset) {
    values.add_speed(offset)
  }
  if duration is Some(offset) {
    values.add_duration(offset)
  }
  if distance is Some(offset) {
    values.add_distance(offset)
  }
  if weight is Some(offset) {
    values.add_weight(offset)
  }
  if datasource_offsets is Some((datasources, metadata)) {
    values.add_datasources(datasources)
    values.add_metadata(metadata)
  }
  values.add_nodes(node_vector)
  values.finish()
}

///|
fn RouteAPI::make_fb_step(
  self : RouteAPI,
  builder : @flatbuffers.Builder,
  geometry : @engine_guidance.LegGeometry,
  step : @engine_guidance.RouteStep,
) -> @flatbuffers.Offset {
  let maneuver_value = step.maneuver
  let coordinate = @geo.FloatCoordinate::from_coordinate(
    maneuver_value.location,
  )
  let maneuver = @fbresult.StepManeuverBuilder::new(builder)
  maneuver.add_location(@fbresult.Position::{
    longitude: Float::from_double(coordinate.lon.0),
    latitude: Float::from_double(coordinate.lat.0),
  })
  maneuver.add_bearing_before(
    maneuver_value.bearing_before.reinterpret_as_uint16(),
  )
  maneuver.add_bearing_after(
    maneuver_value.bearing_after.reinterpret_as_uint16(),
  )
  maneuver.add_type(self.fb_maneuver_type(maneuver_value))
  let modifier = maneuver_value.instruction.direction_modifier_value()
  if is_valid_modifier(maneuver_value) {
    maneuver.add_modifier(self.fb_turn_modifier(modifier))
  }
  if maneuver_value.exit != 0U {
    maneuver.add_exit(maneuver_value.exit.to_byte())
  }
  let maneuver_offset = maneuver.finish()
  let intersections = self.make_fb_intersections(builder, step)
  let mode = builder.create_string(@model.travelModeToString(step.mode))
  let name = builder.create_string(step.name)
  let reference = fb_optional_string(builder, step.ref)
  let pronunciation = fb_optional_string(builder, step.pronunciation)
  let destinations = fb_optional_string(builder, step.destinations)
  let exits = fb_optional_string(builder, step.exits)
  let rotary_name = fb_optional_string(builder, step.rotary_name)
  let rotary_pronunciation = if rotary_name is Some(_) {
    fb_optional_string(builder, step.rotary_pronunciation)
  } else {
    None
  }
  let step_geometry = geometry.locations[step.geometry_begin:step.geometry_end]
  let (polyline, geometry_offset) = self.flatbuffer_geometry(
    builder, step_geometry,
  )
  let step_builder = @fbresult.StepBuilder::new(builder)
  step_builder.add_distance(Float::from_double(step.distance))
  step_builder.add_duration(Float::from_double(step.duration))
  step_builder.add_weight(Float::from_double(step.weight))
  step_builder.add_name(name)
  step_builder.add_mode(mode)
  step_builder.add_driving_side(step.is_left_hand_driving)
  step_builder.add_maneuver(maneuver_offset)
  step_builder.add_intersections(intersections)
  if reference is Some(offset) {
    step_builder.add_ref(offset)
  }
  if pronunciation is Some(offset) {
    step_builder.add_pronunciation(offset)
  }
  if destinations is Some(offset) {
    step_builder.add_destinations(offset)
  }
  if exits is Some(offset) {
    step_builder.add_exits(offset)
  }
  if rotary_name is Some(offset) {
    step_builder.add_rotary_name(offset)
  }
  if rotary_pronunciation is Some(offset) {
    step_builder.add_rotary_pronunciation(offset)
  }
  if polyline {
    step_builder.add_polyline(geometry_offset)
  } else {
    step_builder.add_coordinates(geometry_offset)
  }
  step_builder.finish()
}

///|
fn fb_optional_string(
  builder : @flatbuffers.Builder,
  value : String,
) -> @flatbuffers.Offset? {
  if value.is_empty() {
    None
  } else {
    Some(builder.create_string(value))
  }
}

///|
fn RouteAPI::fb_maneuver_type(
  _self : RouteAPI,
  maneuver : @engine_guidance.StepManeuver,
) -> @fbresult.ManeuverType {
  match maneuver.waypoint_type {
    @engine_guidance.WaypointType::Arrive => @fbresult.ManeuverType::Arrive
    @engine_guidance.WaypointType::Depart => @fbresult.ManeuverType::Depart
    @engine_guidance.WaypointType::None =>
      match maneuver.instruction.turn_type() {
        @model.NewName => @fbresult.ManeuverType::NewName
        @model.Continue => @fbresult.ManeuverType::Continue
        @model.Turn => @fbresult.ManeuverType::Turn
        @model.Merge => @fbresult.ManeuverType::Merge
        @model.OnRamp => @fbresult.ManeuverType::OnRamp
        @model.OffRamp => @fbresult.ManeuverType::OffRamp
        @model.Fork => @fbresult.ManeuverType::Fork
        @model.EndOfRoad => @fbresult.ManeuverType::EndOfRoad
        @model.EnterRoundabout | @model.EnterRoundaboutAtExit =>
          @fbresult.ManeuverType::Roundabout
        @model.EnterAndExitRoundabout | @model.ExitRoundabout =>
          @fbresult.ManeuverType::ExitRoundabout
        @model.EnterRotary | @model.EnterRotaryAtExit =>
          @fbresult.ManeuverType::Rotary
        @model.EnterAndExitRotary | @model.ExitRotary =>
          @fbresult.ManeuverType::ExitRotary
        @model.EnterRoundaboutIntersection
        | @model.EnterRoundaboutIntersectionAtExit =>
          @fbresult.ManeuverType::Roundabout
        @model.EnterAndExitRoundaboutIntersection
        | @model.ExitRoundaboutIntersection =>
          @fbresult.ManeuverType::ExitRoundabout
        @model.StayOnRoundabout => @fbresult.ManeuverType::RoundaboutTurn
        _ => @fbresult.ManeuverType::Notification
      }
    _ => @fbresult.ManeuverType::Notification
  }
}

///|
fn RouteAPI::fb_turn_modifier(
  _self : RouteAPI,
  modifier : @model.DirectionModifierEnum,
) -> @fbresult.Turn {
  match modifier {
    @model.UTurn => @fbresult.Turn::UTurn
    @model.SharpRight => @fbresult.Turn::SharpRight
    @model.Right => @fbresult.Turn::Right
    @model.SlightRight => @fbresult.Turn::SlightRight
    @model.Straight => @fbresult.Turn::Straight
    @model.SlightLeft => @fbresult.Turn::SlightLeft
    @model.Left => @fbresult.Turn::Left
    @model.SharpLeft => @fbresult.Turn::SharpLeft
    _ => @fbresult.Turn::None
  }
}

///|
fn RouteAPI::make_fb_intersections(
  self : RouteAPI,
  builder : @flatbuffers.Builder,
  step : @engine_guidance.RouteStep,
) -> @flatbuffers.Offset {
  let intersections = step.intersections.map(intersection => {
    let coordinate = @geo.FloatCoordinate::from_coordinate(
      intersection.location,
    )
    let bearings = builder.create_vector_i16(intersection.bearings)
    let classes = builder.create_vector_offsets(
      intersection.classes.map(class => builder.create_string(class)),
    )
    let entry = builder.create_vector_bool(intersection.entry)
    let lane_offsets : Array[@flatbuffers.Offset] = []
    if intersection.lanes.lanes_in_turn > 0 {
      let lane_count = intersection.lane_description.length()
      for index, lane_mask in intersection.lane_description {
        let lane_id = lane_count - index - 1
        let valid = lane_id >=
          intersection.lanes.first_lane_from_the_right.to_int() &&
          lane_id <
          intersection.lanes.first_lane_from_the_right.to_int() +
          intersection.lanes.lanes_in_turn.to_int()
        let indications = builder.create_vector_u8(
          self.fb_lane_turns(lane_mask),
        )
        let lane = @fbresult.LaneBuilder::new(builder)
        lane.add_indications(indications)
        lane.add_valid(valid)
        lane_offsets.push(lane.finish())
      }
    }
    let lanes = builder.create_vector_offsets(lane_offsets)
    let value = @fbresult.IntersectionBuilder::new(builder)
    value.add_location(@fbresult.Position::{
      longitude: Float::from_double(coordinate.lon.0),
      latitude: Float::from_double(coordinate.lat.0),
    })
    value.add_bearings(bearings)
    value.add_classes(classes)
    value.add_entry(entry)
    value.add_in_bearing(intersection.in_index.to_uint())
    value.add_out_bearing(intersection.out.to_uint())
    value.add_lanes(lanes)
    value.finish()
  })
  builder.create_vector_offsets(intersections)
}

///|
fn RouteAPI::fb_lane_turns(_self : RouteAPI, mask : @model.Mask) -> Array[Byte] {
  let types = [
    (@model.none, @fbresult.Turn::None),
    (@model.straight, @fbresult.Turn::Straight),
    (@model.sharp_left, @fbresult.Turn::SharpLeft),
    (@model.left, @fbresult.Turn::Left),
    (@model.slight_left, @fbresult.Turn::SlightLeft),
    (@model.slight_right, @fbresult.Turn::SlightRight),
    (@model.right, @fbresult.Turn::Right),
    (@model.sharp_right, @fbresult.Turn::SharpRight),
    (@model.uturn, @fbresult.Turn::UTurn),
    (@model.merge_to_left, @fbresult.Turn::SlightLeft),
    (@model.merge_to_right, @fbresult.Turn::SlightRight),
  ]
  let output : Array[Byte] = []
  for (bit, turn) in types {
    if (mask & bit) != 0 {
      output.push(
        match turn {
          @fbresult.Turn::None => 0
          @fbresult.Turn::UTurn => 1
          @fbresult.Turn::SharpRight => 2
          @fbresult.Turn::Right => 3
          @fbresult.Turn::SlightRight => 4
          @fbresult.Turn::Straight => 5
          @fbresult.Turn::SlightLeft => 6
          @fbresult.Turn::Left => 7
          @fbresult.Turn::SharpLeft => 8
        },
      )
    }
  }
  output
}

///|
fn RouteAPI::flatbuffer_geometry(
  self : RouteAPI,
  builder : @flatbuffers.Builder,
  coordinates : ArrayView[@geo.Coordinate],
) -> (Bool, @flatbuffers.Offset) {
  note_geometry_encoding()
  match self.parameters.geometries {
    GeometriesType::Polyline => {
      let encoded = make_polyline(coordinates)
      (true, builder.create_string(encoded.value))
    }
    GeometriesType::Polyline6 => {
      let encoded = make_polyline(coordinates, precision=1000000U)
      (true, builder.create_string(encoded.value))
    }
    GeometriesType::GeoJSON => {
      note_geojson_vector()
      let positions = coordinates.map(coordinate => {
        let floating = @geo.FloatCoordinate::from_coordinate(coordinate)
        @fbresult.Position::{
          longitude: Float::from_double(floating.lon.0),
          latitude: Float::from_double(floating.lat.0),
        }
      })
      let offset = @fbresult.create_position_vector(builder, positions)
      (false, offset)
    }
  }
}

///|
/// Builds route geometry and annotations for the JSON response.
pub fn RouteAPI::make_response_json(
  self : RouteAPI,
  raw_routes : @engine_types.InternalManyRoutesResult,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  response : @json.Object,
) -> Unit raise {
  let routes : Array[@json.Value] = []
  for raw_route in raw_routes.routes {
    if raw_route.is_valid() {
      routes.push(@json.Value::Object(self.make_route(raw_route)))
    }
  }

  if !self.parameters.base.skip_waypoints {
    let routed_candidates = self.waypoints_as_routed(
      raw_routes, waypoint_candidates,
    )
    ignore(
      response.values.get_or_init("waypoints", () => {
        @json.Value::Array(self.base.make_waypoints(routed_candidates[:]))
      }),
    )
  }
  ignore(
    response.values.get_or_init("routes", () => {
      @json.Value::Array({ values: routes, })
    }),
  )
  ignore(
    response.values.get_or_init("code", () => {
      @json.Value::String({ value: "Ok", })
    }),
  )
  let timestamp = self.base.facade.get_timestamp()
  if !timestamp.is_empty() {
    ignore(
      response.values.get_or_init("data_version", () => {
        @json.Value::String({ value: timestamp, })
      }),
    )
  }
}

///|
/// Builds the JSON route object used by route, match, and trip responses.
pub fn RouteAPI::make_route(
  self : RouteAPI,
  raw_route : @engine_types.InternalRouteResult,
) -> @json.Object raise {
  let (legs, leg_geometries) = self.make_legs(raw_route)
  let route = @engine_guidance.assembleRoute(legs[:])
  let overview = self.make_overview(leg_geometries[:])
  let overview_by_legs : Array[@json.Value] = []
  if self.parameters.overview == OverviewType::ByLegs {
    for geometry in leg_geometries {
      overview_by_legs.push(self.make_geometry(geometry.locations[:]))
    }
  }
  let step_geometries : Array[@json.Value] = []
  for index, leg in legs {
    let geometry = leg_geometries[index]
    for step in leg.steps {
      step_geometries.push(
        self.make_geometry(
          geometry.locations[step.geometry_begin:step.geometry_end],
        ),
      )
    }
  }
  let annotations = self.make_annotations(leg_geometries[:])
  let leg_json = make_route_legs(
    legs, overview_by_legs, step_geometries, annotations,
  )
  make_route(route, leg_json, overview, self.base.facade.get_weight_name())
}

///|
fn RouteAPI::make_legs(
  self : RouteAPI,
  raw_route : @engine_types.InternalRouteResult,
) -> (Array[@engine_guidance.RouteLeg], Array[@engine_guidance.LegGeometry]) raise {
  let facade = self.base.facade
  let legs : Array[@engine_guidance.RouteLeg] = []
  let geometries : Array[@engine_guidance.LegGeometry] = []
  for index, endpoints in raw_route.leg_endpoints {
    let path = raw_route.unpacked_path_segments[index]
    let source_reverse = raw_route.source_traversed_in_reverse[index]
    let target_reverse = raw_route.target_traversed_in_reverse[index]
    let leg = @engine_guidance.assembleLeg(
      facade,
      path[:],
      endpoints.source_phantom,
      endpoints.target_phantom,
      target_reverse,
    )
    let need_geometry = self.parameters.steps ||
      self.parameters.annotations ||
      self.parameters.overview != OverviewType::False
    let mut geometry = if need_geometry {
      @engine_guidance.assembleGeometry(
        facade,
        path[:],
        endpoints.source_phantom,
        endpoints.target_phantom,
        source_reverse,
        target_reverse,
      )
    } else {
      @engine_guidance.LegGeometry::{
        locations: [],
        segment_offsets: [],
        segment_distances: [],
        node_ids: [],
        annotations: [],
      }
    }

    if self.parameters.steps {
      leg.summary = @engine_guidance.assembleSummary(
        facade,
        path[:],
        endpoints.target_phantom,
        target_reverse,
      )
      let steps = @engine_guidance.assembleSteps(
        facade,
        path[:],
        geometry,
        endpoints.source_phantom,
        endpoints.target_phantom,
        source_reverse,
        target_reverse,
      )
      @engine_guidance.apply_overrides(facade, steps, geometry)
      let max_collapse_distance = facade.get_max_collapse_distance()
      let collapsed = @engine_guidance.collapse_segregated_turn_instructions(
        steps[:],
        max_collapse_distance,
      )
      @engine_guidance.trim_short_segments(collapsed, geometry)
      let roundabout_steps = @engine_guidance.handle_roundabouts(collapsed[:])
      let merged = @engine_guidance.collapse_turn_instructions(
        roundabout_steps[:],
        max_collapse_distance,
      )
      let lane_steps = @engine_guidance.anticipate_lane_change(merged[:])
      let intersection_steps = @engine_guidance.build_intersections(
        lane_steps[:],
      )
      let named_steps = @engine_guidance.suppress_short_name_segments(
        intersection_steps[:],
      )
      leg.steps = @engine_guidance.assign_relative_locations(
        named_steps[:],
        geometry,
        endpoints.source_phantom,
        endpoints.target_phantom,
      )
      geometry = @engine_guidance.resync_geometry(geometry, leg.steps[:])
    }
    legs.push(leg)
    geometries.push(geometry)
  }
  (legs, geometries)
}

///|
fn RouteAPI::make_geometry(
  self : RouteAPI,
  coordinates : ArrayView[@geo.Coordinate],
) -> @json.Value {
  note_json_geometry_build()
  match self.parameters.geometries {
    GeometriesType::GeoJSON =>
      @json.Value::Object(make_geojson_geometry(coordinates))
    GeometriesType::Polyline =>
      @json.Value::String({ value: make_polyline(coordinates).value, })
    GeometriesType::Polyline6 =>
      @json.Value::String({
        value: make_polyline(coordinates, precision=1000000U).value,
      })
  }
}

///|
fn RouteAPI::make_overview(
  self : RouteAPI,
  geometries : ArrayView[@engine_guidance.LegGeometry],
) -> @json.Value? {
  match self.parameters.overview {
    OverviewType::False | OverviewType::ByLegs => None
    OverviewType::Simplified | OverviewType::Full =>
      Some(
        self.make_geometry(
          @engine_guidance.assembleOverview(
            geometries,
            self.parameters.overview == OverviewType::Simplified,
          )[:],
        ),
      )
  }
}

///|
fn RouteAPI::make_annotations(
  self : RouteAPI,
  geometries : ArrayView[@engine_guidance.LegGeometry],
) -> Array[@json.Object] {
  let requested = if self.parameters.annotations &&
    self.parameters.annotations_type == RouteAnnotationsType::None {
    RouteAnnotationsType::All
  } else {
    self.parameters.annotations_type
  }
  if requested == RouteAnnotationsType::None {
    return []
  }
  let output : Array[@json.Object] = []
  for geometry in geometries {
    let values = Map([], capacity=7)
    if requested.intersects(RouteAnnotationsType::Speed) {
      let mut previous_speed = 0.0
      values.set(
        "speed",
        @json.Value::Array({
          values: geometry.annotations.map(annotation => {
            if annotation.duration < 2.2250738585072014e-308 {
              @json.Value::Number({ value: previous_speed, })
            } else {
              let speed = @math.round(
                  annotation.distance / annotation.duration * 10.0,
                ) /
                10.0
              previous_speed = @json.clamp_float(speed)
              @json.Value::Number({ value: previous_speed, })
            }
          }),
        }),
      )
    }
    if requested.intersects(RouteAnnotationsType::Duration) {
      values.set(
        "duration",
        @json.Value::Array({
          values: geometry.annotations.map(a => {
            @json.Value::Number({ value: a.duration, })
          }),
        }),
      )
    }
    if requested.intersects(RouteAnnotationsType::Distance) {
      values.set(
        "distance",
        @json.Value::Array({
          values: geometry.annotations.map(a => {
            @json.Value::Number({ value: a.distance, })
          }),
        }),
      )
    }
    if requested.intersects(RouteAnnotationsType::Weight) {
      values.set(
        "weight",
        @json.Value::Array({
          values: geometry.annotations.map(a => {
            @json.Value::Number({ value: a.weight, })
          }),
        }),
      )
    }
    if requested.intersects(RouteAnnotationsType::Datasources) {
      values.set(
        "datasources",
        @json.Value::Array({
          values: geometry.annotations.map(a => {
            @json.Value::Number({ value: a.datasource.to_double(), })
          }),
        }),
      )
      let names : Array[@json.Value] = []
      for id in 0..<255 {
        let name = self.base.facade.get_datasource_name(id.to_byte())
        if name.is_empty() {
          break
        }
        names.push(@json.Value::String({ value: name, }))
      }
      values.set(
        "metadata",
        @json.Value::Object({
          values: Map([
            ("datasource_names", @json.Value::Array({ values: names, })),
          ]),
        }),
      )
    }
    if requested.intersects(RouteAnnotationsType::Nodes) {
      values.set(
        "nodes",
        @json.Value::Array({
          values: geometry.node_ids.map(id => {
            @json.Value::Number({
              value: self.base.facade
              .get_osm_node_id_of_node(id)
              .value()
              .to_double(),
            })
          }),
        }),
      )
    }
    output.push({ values, })
  }
  output
}

///|
fn RouteAPI::waypoints_as_routed(
  _self : RouteAPI,
  raw_routes : @engine_types.InternalManyRoutesResult,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
) -> Array[@engine_types.PhantomNodeCandidates] {
  let mut first_valid : @engine_types.InternalRouteResult? = None
  for route in raw_routes.routes {
    if first_valid is None && route.is_valid() {
      first_valid = Some(route)
    }
  }
  match first_valid {
    None => waypoint_candidates.to_owned()
    Some(route) if route.leg_endpoints.length() + 1 !=
      waypoint_candidates.length() => waypoint_candidates.to_owned()
    Some(route) => {
      let candidates = waypoint_candidates.map(group => group.copy())
      for index in 0..<candidates.length() {
        let used = if index == 0 {
          route.leg_endpoints[0].source_phantom
        } else {
          route.leg_endpoints[index - 1].target_phantom
        }
        if !candidates[index].is_empty() &&
          candidates[index][0].location != used.location {
          let found = candidates[index].find_index(c => {
            c.location == used.location
          })
          match found {
            Some(position) => {
              let first = candidates[index][0]
              candidates[index][0] = candidates[index][position]
              candidates[index][position] = first
            }
            None => ()
          }
        }
      }
      candidates
    }
  }
}
