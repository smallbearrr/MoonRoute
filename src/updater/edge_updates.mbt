// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/updater/updater.cpp

///|
fn mark_turn_geometries(
  updated_segments : Array[@base.GeometryID],
  updated_turns : Array[Int32],
  edges : Array[@model.EdgeBasedEdge],
  node_data : @model.EdgeBasedNodeDataContainer,
) -> Unit {
  if updated_turns.is_empty() {
    return
  }
  let turns : Map[UInt32, Unit] = Map([])
  for turn in updated_turns {
    turns[turn.reinterpret_as_uint()] = ()
  }
  for edge in edges {
    if turns.contains(edge.data.turn_id) {
      updated_segments.push(node_data.get_geometry_id(edge.source))
    }
  }
}

///|
fn update_edges(
  updated_segments : Array[@base.GeometryID],
  edges : Array[@model.EdgeBasedEdge],
  node_data : @model.EdgeBasedNodeDataContainer,
  segment_data : @model.SegmentDataContainer,
  node_weights : Array[@base.EdgeWeight],
  node_durations : Array[@base.EdgeDuration],
  turn_weights : Array[@base.TurnPenalty],
  turn_durations : Array[@base.TurnPenalty],
) -> Unit raise {
  if updated_segments.is_empty() {
    return
  }
  let costs : Map[(UInt32, Bool), (Int32, Int32, Int32)] = Map([])
  for geometry in updated_segments {
    let key = (geometry.id, geometry.forward)
    if !costs.contains(key) {
      let (weight, duration) = sum_segment_costs(segment_data, geometry)
      let minimum = segment_data.get_forward_geometry(geometry.id).length()
      costs[key] = (weight, duration, minimum)
    }
  }
  for edge in edges {
    let geometry = node_data.get_geometry_id(edge.source)
    guard costs.get((geometry.id, geometry.forward))
      is Some((weight, duration, minimum)) else {
      continue
    }
    let source = edge.source.reinterpret_as_int()
    let node_flag = node_weights[source].value() & 0x80000000
    node_weights[source] = @base.to_alias(weight | node_flag)
    node_durations[source] = @base.to_alias(duration)
    if weight == @base.invalid_edge_weight.value() {
      edge.data.weight = @base.invalid_edge_weight
      continue
    }

    let turn = edge.data.turn_id.reinterpret_as_int()
    if turn < 0 ||
      turn >= turn_weights.length() ||
      turn >= turn_durations.length() {
      raise @base.exception(
        "Edge turn ID is out of range: \{edge.data.turn_id}",
      )
    }
    edge.data.weight = @base.to_alias(
      add_turn_penalty(edge, weight, minimum, turn_weights, "weight"),
    )
    edge.data.duration = @base.to_alias(
      add_turn_penalty(edge, duration, minimum, turn_durations, "duration"),
    )
  }
}

///|
fn sum_segment_costs(
  data : @model.SegmentDataContainer,
  geometry : @base.GeometryID,
) -> (Int32, Int32) {
  let (weights, durations) = if geometry.forward {
    (
      data.get_forward_weights(geometry.id),
      data.get_forward_durations(geometry.id),
    )
  } else {
    (
      data.get_reverse_weights(geometry.id),
      data.get_reverse_durations(geometry.id),
    )
  }
  let mut weight = 0
  for index in 0..<weights.length() {
    let segment_weight = weights[index]
    if segment_weight == @base.invalid_segment_weight {
      weight = @base.invalid_edge_weight.value()
      break
    }
    weight += segment_weight.value().reinterpret_as_int()
  }
  let mut duration = 0U
  for index in 0..<durations.length() {
    duration += durations[index].value()
  }
  (weight, duration.reinterpret_as_int())
}

///|
fn add_turn_penalty(
  edge : @model.EdgeBasedEdge,
  cost : Int32,
  minimum : Int32,
  penalties : Array[@base.TurnPenalty],
  kind : String,
) -> Int32 {
  let turn = edge.data.turn_id.reinterpret_as_int()
  let penalty = penalties[turn].value().to_int()
  if cost + penalty >= minimum {
    return cost + penalty
  }
  if penalty < 0 {
    updater_log(
      @base.LogWarning,
      "turn penalty \{penalty} for turn_id \{edge.data.turn_id} (edge \{edge.source} -> \{edge.target}) is too negative: clamping turn \{kind} to \{minimum}",
    )
    let clamped = Int16::from_int(minimum - cost)
    penalties[turn] = @base.to_alias(clamped)
    cost + clamped.to_int()
  } else {
    minimum + penalty
  }
}

///|
fn check_weights_consistency(
  edges : Array[@model.EdgeBasedEdge],
  nodes : @model.EdgeBasedNodeDataContainer,
  segments : @model.SegmentDataContainer,
) -> Unit {
  for edge in edges {
    let geometry = nodes.get_geometry_id(edge.source)
    let weights = if geometry.forward {
      segments.get_forward_weights(geometry.id)
    } else {
      segments.get_reverse_weights(geometry.id)
    }
    let mut total = 0U
    for index in 0..<weights.length() {
      total += weights[index].value()
    }
    let weight = total.reinterpret_as_int()
    let edge_weight = edge.data.weight.value()
    if weight > edge_weight {
      updater_log(
        @base.LogWarning,
        "\{geometry.id} vs \{edge.data.turn_id}:\{weight} > \{edge_weight}",
      )
    }
  }
}
