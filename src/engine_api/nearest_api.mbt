// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/nearest_api.hpp

///|
pub struct NearestAPI {
  priv base : BaseAPI
  parameters : NearestParameters
}

///|
pub fn NearestAPI::new(
  facade : &@engine_datafacade.BaseDataFacade,
  parameters : NearestParameters,
) -> NearestAPI {
  { base: BaseAPI::new(facade, parameters.base), parameters, }
}

///|
pub fn NearestAPI::make_waypoints(
  self : NearestAPI,
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
) -> @json.JsonArray raise {
  self.base.make_waypoints(candidates)
}

///|
pub fn NearestAPI::make_waypoints_flatbuffers(
  self : NearestAPI,
  builder : @flatbuffers.Builder,
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
) -> @flatbuffers.Offset raise {
  self.base.make_waypoints_flatbuffers(builder, candidates)
}

///|
pub fn NearestAPI::make_response(
  self : NearestAPI,
  phantom_nodes : ArrayView[Array[@engine_types.PhantomNodeWithDistance]],
  response : ResultT,
) -> Unit raise {
  // The number of groups is expected to match the input coordinate count.
  match response {
    FlatBufferBuilder(builder) =>
      self.make_response_flatbuffers(phantom_nodes, builder)
    JsonObject(object) => self.make_response_json(phantom_nodes, object)
    String(_) =>
      raise @base.Exception("Nearest response requires JSON or FlatBuffers")
  }
}

///|
let no_segment_message = "Could not find a matching segment for coordinate"

///|
pub fn NearestAPI::make_response_flatbuffers(
  self : NearestAPI,
  phantom_nodes : ArrayView[Array[@engine_types.PhantomNodeWithDistance]],
  builder : @flatbuffers.Builder,
) -> Unit raise {
  let timestamp = self.base.facade.get_timestamp()
  let data_version : @flatbuffers.Offset? = if timestamp.is_empty() {
    None
  } else {
    Some(builder.create_string(timestamp))
  }
  let single_coordinate = phantom_nodes.length() == 1
  let waypoints : @flatbuffers.Offset? = if self.parameters.base.skip_waypoints {
    None
  } else if single_coordinate {
    Some(self.make_waypoint_vector(builder, phantom_nodes[0]))
  } else {
    Some(
      builder.create_vector_offsets(
        phantom_nodes.map(nodes => {
          if nodes.is_empty() {
            let message = builder.create_string(no_segment_message)
            let code = builder.create_string("NoSegment")
            let error = @fbresult.ErrorBuilder::new(builder)
            error.add_code(code)
            error.add_message(message)
            let error_offset = error.finish()
            let group = @fbresult.WaypointGroupBuilder::new(builder)
            group.add_matched(false)
            group.add_error(error_offset)
            group.finish()
          } else {
            let matches = self.make_waypoint_vector(builder, nodes)
            let group = @fbresult.WaypointGroupBuilder::new(builder)
            group.add_matched(true)
            group.add_waypoints(matches)
            group.finish()
          }
        }),
      ),
    )
  }
  let result = @fbresult.FBResultBuilder::new(builder)
  if waypoints is Some(offset) {
    if single_coordinate {
      result.add_waypoints(offset)
    } else {
      result.add_waypoints_grouped(offset)
    }
  }
  if data_version is Some(offset) {
    result.add_data_version(offset)
  }
  builder.finish(result.finish())
}

///|
fn NearestAPI::make_waypoint_vector(
  self : NearestAPI,
  builder : @flatbuffers.Builder,
  nodes : ArrayView[@engine_types.PhantomNodeWithDistance],
) -> @flatbuffers.Offset raise {
  builder.create_vector_offsets(
    nodes.map(fn(candidate) raise {
      let phantom = candidate.phantom_node
      let (first, second) = self.make_nodes(phantom)
      let waypoint = self.base.make_waypoint_flatbuffers(builder, [phantom])
      waypoint.add_nodes({ first, second, })
      waypoint.finish()
    }),
  )
}

///|
pub fn NearestAPI::make_response_json(
  self : NearestAPI,
  phantom_nodes : ArrayView[Array[@engine_types.PhantomNodeWithDistance]],
  response : @json.Object,
) -> Unit raise {
  if !self.parameters.base.skip_waypoints {
    let waypoints = if phantom_nodes.length() == 1 {
      self.make_waypoint_array(phantom_nodes[0])
    } else {
      let values = phantom_nodes.map(nodes => {
        if nodes.is_empty() {
          @json.Value::Object({
            values: Map([
              ("code", @json.Value::String({ value: "NoSegment", })),
              ("message", @json.Value::String({ value: no_segment_message, })),
            ]),
          })
        } else {
          @json.Value::Array(self.make_waypoint_array(nodes))
        }
      })
      @json.JsonArray::{ values, }
    }
    insert_json_field(response, "waypoints", @json.Value::Array(waypoints))
  }
  finish_json_response(self.base, response)
}

///|
fn NearestAPI::make_waypoint_array(
  self : NearestAPI,
  nodes : ArrayView[@engine_types.PhantomNodeWithDistance],
) -> @json.JsonArray raise {
  let values = nodes.map(fn(candidate) raise {
    let phantom = candidate.phantom_node
    let waypoint = self.base.make_waypoint([phantom])
    let (from_node, to_node) = self.make_nodes(phantom)
    insert_json_field(
      waypoint,
      "nodes",
      @json.Value::Array({
        values: [
          @json.Value::Number({ value: from_node.to_double(), }),
          @json.Value::Number({ value: to_node.to_double(), }),
        ],
      }),
    )
    @json.Value::Object(waypoint)
  })
  { values, }
}

///|
fn NearestAPI::make_nodes(
  self : NearestAPI,
  phantom : @engine_types.PhantomNode,
) -> (UInt64, UInt64) {
  let facade = self.base.facade
  let position = phantom.fwd_segment_position.to_int()
  let forward = phantom.forward_segment_id
  let reverse = phantom.reverse_segment_id
  let osm_node_id = node => facade.get_osm_node_id_of_node(node).value()
  let forward_geometry = if forward.enabled {
    let geometry_id = facade.get_geometry_index(forward.id).id
    Some(facade.get_uncompressed_forward_geometry(geometry_id))
  } else {
    None
  }
  let to_node = match forward_geometry {
    Some(geometry) => osm_node_id(geometry[position])
    None => 0UL
  }

  if reverse.enabled {
    let geometry_id = facade.get_geometry_index(reverse.id).id
    let geometry = facade.get_uncompressed_forward_geometry(geometry_id)
    (osm_node_id(geometry[position + 1]), to_node)
  } else {
    match forward_geometry {
      Some(geometry) if position > 0 =>
        (osm_node_id(geometry[position - 1]), to_node)
      // At the start of a one-way geometry the segment uses its first two nodes.
      Some(geometry) => (to_node, osm_node_id(geometry[1]))
      None => (0UL, to_node)
    }
  }
}

///|
fn insert_json_field(
  response : @json.Object,
  key : String,
  value : @json.Value,
) -> Unit {
  ignore(response.values.get_or_init(key, () => value))
}

///|
fn finish_json_response(base : BaseAPI, response : @json.Object) -> Unit {
  insert_json_field(response, "code", @json.Value::String({ value: "Ok", }))
  let timestamp = base.facade.get_timestamp()
  if !timestamp.is_empty() {
    insert_json_field(
      response,
      "data_version",
      @json.Value::String({ value: timestamp, }),
    )
  }
}
