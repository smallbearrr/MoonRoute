// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/base_api.hpp

///|
pub const INTERSECTION_DELIMITER : String = " / "

///|
pub struct BaseAPI {
  facade : &@engine_datafacade.BaseDataFacade
  parameters : BaseParameters
}

///|
pub fn BaseAPI::new(
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : BaseParameters,
) -> BaseAPI {
  { facade, parameters, }
}

///|
/// Builds one JSON waypoint per input coordinate.
pub fn BaseAPI::make_waypoints(
  self : BaseAPI,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
) -> @json.JsonArray raise {
  // The number of candidate groups is expected to match the coordinate count.
  let values = Array::makei(self.parameters.coordinates.length(), _ => {
    @json.Value::String({ value: "", })
  })
  for index, candidates in waypoint_candidates {
    values[index] = @json.Value::Object(self.make_waypoint(candidates))
  }
  { values, }
}

///|
/// Collects names in first-seen order after applying the supplied filter.
pub fn BaseAPI::unique_names(
  candidates : ArrayView[@engine_types.PhantomNode],
  to_name : (@engine_types.PhantomNode) -> String raise?,
  keep_name : (String) -> Bool,
) -> Array[String] raise? {
  let names = []
  let seen : Map[String, Unit] = Map([])
  for phantom in candidates {
    let name = to_name(phantom)
    if keep_name(name) && !seen.contains(name) {
      seen.set(name, ())
      names.push(name)
    }
  }
  names
}

///|
fn BaseAPI::waypoint_name(
  self : BaseAPI,
  candidates : ArrayView[@engine_types.PhantomNode],
) -> String raise {
  BaseAPI::unique_names(
    candidates,
    fn(phantom) raise {
      let name_index = self.facade.get_name_index(phantom.forward_segment_id.id)
      self.facade.get_name_for_id(name_index)
    },
    name => !name.is_empty(),
  ).join(INTERSECTION_DELIMITER)
}

///|
fn BaseAPI::waypoint_segment_hint(
  self : BaseAPI,
) -> @engine_datafacade.SegmentHint {
  // The default segment payload has the required size.
  try! @engine_datafacade.SegmentHint::new(
    data_checksum=self.facade.get_check_sum(),
  )
}

///|
fn BaseAPI::waypoint_hint(
  self : BaseAPI,
  candidate_count : Int32,
) -> @engine_datafacade.Hint {
  let segment_hints = Array::makei(candidate_count, _ => {
    self.waypoint_segment_hint()
  })
  @engine_datafacade.Hint::new(segment_hints~)
}

///|
pub fn BaseAPI::make_waypoint(
  self : BaseAPI,
  candidates : ArrayView[@engine_types.PhantomNode],
) -> @json.Object raise {
  let name = self.waypoint_name(candidates)
  let snapped_location = @engine_types.candidatesSnappedLocation(candidates)
  let input_location = @engine_types.candidatesInputLocation(candidates)
  if self.parameters.generate_hints {
    let hint = self.waypoint_hint(candidates.length())
    let distance = @geo.great_circle_distance(snapped_location, input_location)
    make_waypoint_with_hint(snapped_location, distance, name, hint)
  } else {
    let distance = @geo.great_circle_distance(snapped_location, input_location)
    make_waypoint(snapped_location, distance, name)
  }
}

///|
pub fn BaseAPI::make_waypoints_flatbuffers(
  self : BaseAPI,
  builder : @flatbuffers.Builder,
  waypoint_candidates : ArrayView[@engine_types.PhantomNodeCandidates],
) -> @flatbuffers.Offset raise {
  // The number of candidate groups is expected to match the coordinate count.
  let waypoints = Array::make(self.parameters.coordinates.length(), @flatbuffers.Offset::{
    pos: 0U,
  })
  for index, candidates in waypoint_candidates {
    waypoints[index] = self
      .make_waypoint_flatbuffers(builder, candidates)
      .finish()
  }
  builder.create_vector_offsets(waypoints)
}

///|
/// Starts a FlatBuffers waypoint so the caller can add service-specific fields before finishing.
pub fn BaseAPI::make_waypoint_flatbuffers(
  self : BaseAPI,
  builder : @flatbuffers.Builder,
  candidates : ArrayView[@engine_types.PhantomNode],
) -> @fbresult.WaypointBuilder raise {
  let snapped_location = @engine_types.candidatesSnappedLocation(candidates)
  let input_location = @engine_types.candidatesInputLocation(candidates)
  let location : @fbresult.Position = {
    longitude: Float::from_double(
      @geo.to_floating_longitude(snapped_location.lon).0,
    ),
    latitude: Float::from_double(
      @geo.to_floating_latitude(snapped_location.lat).0,
    ),
  }
  let name = builder.create_string(self.waypoint_name(candidates))
  let hint = if self.parameters.generate_hints {
    Some(
      builder.create_string(self.waypoint_hint(candidates.length()).to_base64()),
    )
  } else {
    None
  }
  let waypoint = @fbresult.WaypointBuilder::new(builder)
  waypoint.add_location(location)
  waypoint.add_distance(
    Float::from_double(
      @geo.great_circle_distance(snapped_location, input_location),
    ),
  )
  waypoint.add_name(name)
  if hint is Some(offset) {
    waypoint.add_hint(offset)
  }
  waypoint
}
