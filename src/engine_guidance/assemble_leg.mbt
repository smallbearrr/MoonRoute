// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/assemble_leg.hpp

///|
const MAX_USED_SEGMENTS : Int32 = 2

///|
priv struct NamedSegment {
  duration : @base.EdgeDuration
  position : UInt32
  name_id : @base.StringViewID
}

///|
fn summarize_route(
  facade : &@datafacade.BaseDataFacade,
  route_data : ArrayView[@engine_types.PathData],
  target_node : @engine_types.PhantomNode,
  target_traversed_in_reverse : Bool,
  segment_number : Int32,
) -> Array[@base.StringViewID] {
  let segments : Array[NamedSegment] = []
  for index, point in route_data {
    segments.push({
      duration: point.duration_until_turn,
      position: index.reinterpret_as_uint(),
      name_id: facade.get_name_index(point.from_edge_based_node),
    })
  }
  let target_duration = if target_traversed_in_reverse {
    target_node.reverse_duration
  } else {
    target_node.forward_duration
  }
  let target_node_id = if target_traversed_in_reverse {
    target_node.reverse_segment_id.id
  } else {
    target_node.forward_segment_id.id
  }
  if target_duration > @base.to_alias(1) {
    segments.push({
      duration: target_duration,
      position: route_data.length().reinterpret_as_uint(),
      name_id: facade.get_name_index(target_node_id),
    })
  }
  segments.sort_by(fn(a, b) {
    if a.name_id == b.name_id {
      a.position.compare(b.position)
    } else {
      a.name_id.compare(b.name_id)
    }
  })
  let collapsed : Array[NamedSegment] = []
  for segment in segments {
    if !collapsed.is_empty() &&
      collapsed[collapsed.length() - 1].name_id == segment.name_id {
      let previous = collapsed[collapsed.length() - 1]
      collapsed[collapsed.length() - 1] = {
        ..previous,
        duration: previous.duration + segment.duration,
      }
    } else {
      collapsed.push(segment)
    }
  }
  let named : Array[NamedSegment] = []
  for segment in collapsed {
    if segment.name_id != @base.EMPTY_STRINGVIEWID {
      named.push(segment)
    }
  }
  named.sort_by(fn(a, b) {
    if a.duration == b.duration {
      a.position.compare(b.position)
    } else {
      Compare::compare(b.duration, a.duration)
    }
  })
  let selected = named[:named.length().min(segment_number)].to_owned()
  selected.sort_by(fn(a, b) { a.position.compare(b.position) })
  let summary = Array::make(segment_number, @base.EMPTY_STRINGVIEWID)
  for i, segment in selected {
    summary[i] = segment.name_id
  }
  summary
}

///|
pub fn assembleSummary(
  facade : &@datafacade.BaseDataFacade,
  route_data : ArrayView[@engine_types.PathData],
  target_node : @engine_types.PhantomNode,
  target_traversed_in_reverse : Bool,
) -> String raise @base.DisabledDatasetException {
  let summary = summarize_route(
    facade,
    route_data,
    target_node,
    target_traversed_in_reverse,
    MAX_USED_SEGMENTS,
  )
  let names : Array[String] = []
  for name_id in summary {
    let name = facade.get_name_for_id(name_id)
    let value = if name.is_empty() {
      facade.get_ref_for_id(name_id)
    } else {
      name
    }
    if !value.is_empty() {
      names.push(value)
    }
  }
  names.join(", ")
}

///|
pub fn assembleLeg(
  facade : &@datafacade.BaseDataFacade,
  route_data : ArrayView[@engine_types.PathData],
  source_node : @engine_types.PhantomNode,
  target_node : @engine_types.PhantomNode,
  target_traversed_in_reverse : Bool,
) -> RouteLeg {
  let mut distance = 0.0
  let mut previous_coordinate = source_node.location
  for point in route_data {
    let coordinate = path_coordinate(facade, point)
    distance = distance +
      @geo.great_circle_distance(previous_coordinate, coordinate)
    previous_coordinate = coordinate
  }
  distance = distance +
    @geo.great_circle_distance(previous_coordinate, target_node.location)
  let target_duration = if target_traversed_in_reverse {
    target_node.reverse_duration
  } else {
    target_node.forward_duration
  }
  let target_weight = if target_traversed_in_reverse {
    target_node.reverse_weight
  } else {
    target_node.forward_weight
  }
  let mut duration = 0
  let mut weight = 0
  for point in route_data {
    duration = duration + @base.from_alias(point.duration_until_turn)
    weight = weight + @base.from_alias(point.weight_until_turn)
  }
  duration = duration + @base.from_alias(target_duration)
  weight = weight + @base.from_alias(target_weight)
  if route_data.is_empty() {
    let source_duration = if target_traversed_in_reverse {
      source_node.reverse_duration
    } else {
      source_node.forward_duration
    }
    let source_weight = if target_traversed_in_reverse {
      source_node.reverse_weight
    } else {
      source_node.forward_weight
    }
    weight = weight - @base.from_alias(source_weight)
    duration = (duration - @base.from_alias(source_duration)).max(0)
  }
  RouteLeg::{
    distance: (distance * 10.0).round() / 10.0,
    duration: duration.to_double() / 10.0,
    weight: weight.to_double() / facade.get_weight_multiplier(),
    summary: "",
    steps: [],
  }
}
