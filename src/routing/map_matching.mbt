// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/map_matching.hpp, src/engine/routing_algorithms/map_matching.cpp
// Original copyright notice retained below.

///|
pub type CandidateList = Array[@engine_types.PhantomNodeWithDistance]

///|
pub type CandidateLists = Array[CandidateList]

///|
pub type SubMatchingList = Array[@map_matching.SubMatching]

///|
pub const DEFAULT_GPS_PRECISION : Double = 5.0

///|
const MAX_BROKEN_STATES : UInt32 = 10

///|
const MATCHING_BETA : Double = 10.0

///|
const MAX_DISTANCE_DELTA : Double = 2000.0

///|
fn median_sample_time(timestamps : ArrayView[UInt32]) -> UInt32 {
  let sample_times = Array::makei(timestamps.length() - 1, i => {
    timestamps[i + 1] - timestamps[i]
  })
  sample_times.sort()
  sample_times[sample_times.length() / 2]
}

///|
fn update_match_states(
  model : @map_matching.HiddenMarkovModel[@engine_types.PhantomNodeWithDistance],
  previous : Int32,
  current : Int32,
  trace_distance : Double,
  max_distance_delta : Double,
  weight_upper_bound : @base.EdgeWeight,
  transition : @map_matching.TransitionLogProbability,
  network_distance : (
    @engine_types.PhantomNode,
    @engine_types.PhantomNode,
    @base.EdgeWeight,
  ) -> Double raise?,
) -> Unit raise? {
  let previous_scores = model.viterbi[previous]
  let current_scores = model.viterbi[current]
  let previous_candidates = model.candidates_list[previous]
  let current_candidates = model.candidates_list[current]
  let previous_pruned = model.pruned[previous]
  let current_pruned = model.pruned[current]
  let current_parents = model.parents[current]
  let current_distances = model.path_distances[current]
  let current_emissions = model.emission_log_probabilities[current]

  for s in 0..<previous_scores.length() {
    if previous_pruned[s] {
      continue
    }
    for next in 0..<current_scores.length() {
      let score = previous_scores[s] + current_emissions[next]
      if current_scores[next] > score {
        continue
      }
      let distance = network_distance(
        previous_candidates[s].phantom_node,
        current_candidates[next].phantom_node,
        weight_upper_bound,
      )
      let distance_delta = (distance - trace_distance).abs()
      if distance_delta >= max_distance_delta {
        continue
      }
      let score = score + transition.call(distance_delta)
      if score > current_scores[next] {
        current_scores[next] = score
        current_parents[next] = (
          previous.reinterpret_as_uint(),
          s.reinterpret_as_uint(),
        )
        current_distances[next] = Float::from_double(distance)
        current_pruned[next] = false
        model.breakage[current] = false
      }
    }
  }
}

///|
fn reconstruct_sub_matching(
  model : @map_matching.HiddenMarkovModel[@engine_types.PhantomNodeWithDistance],
  trace_coordinates : ArrayView[@geo.Coordinate],
  begin : Int32,
  end : Int32,
  confidence : @map_matching.MatchingConfidence,
) -> @map_matching.SubMatching? {
  let mut last = end - 1
  while last >= begin && model.breakage[last] {
    last -= 1
  }
  let mut first = begin
  while first < end && model.breakage[first] {
    first += 1
  }
  if last <= first {
    return None
  }

  let scores = model.viterbi[last]
  let mut best = 0
  for s in 1..<scores.length() {
    if scores[s] > scores[best] {
      best = s
    }
  }
  let reconstructed = []
  for timestamp = last, candidate = best {
    reconstructed.push((timestamp, candidate))
    model.viterbi_reachable[timestamp][candidate] = true
    let (parent_timestamp, parent_candidate) = model.parents[timestamp][candidate]
    if timestamp <= first || parent_timestamp.reinterpret_as_int() == timestamp {
      break
    }
    continue parent_timestamp.reinterpret_as_int(),
      parent_candidate.reinterpret_as_int()
  }
  if reconstructed.length() < 2 {
    return None
  }

  // Follow the other final candidates back to states that can reach the end.
  for s in 0..<scores.length() {
    let mut timestamp = last
    let mut candidate = s
    while timestamp > first {
      if model.viterbi_reachable[timestamp][candidate] ||
        model.pruned[timestamp][candidate] {
        break
      }
      model.viterbi_reachable[timestamp][candidate] = true
      let (parent_timestamp, parent_candidate) = model.parents[timestamp][candidate]
      timestamp = parent_timestamp.reinterpret_as_int()
      candidate = parent_candidate.reinterpret_as_int()
    }
    model.viterbi_reachable[timestamp][candidate] = true
  }

  let indices = Array(capacity=reconstructed.length())
  let nodes = Array(capacity=reconstructed.length())
  let alternatives_count = Array(capacity=reconstructed.length())
  let mut matching_distance = 0.0
  let mut trace_distance = 0.0
  for i = reconstructed.length() - 1; i >= 0; i = i - 1 {
    let (timestamp, candidate) = reconstructed[i]
    let phantom = model.candidates_list[timestamp][candidate].phantom_node
    indices.push(timestamp.reinterpret_as_uint())
    nodes.push({ ..phantom, })
    let mut routes_count = 0U
    for reachable in model.viterbi_reachable[timestamp] {
      if reachable {
        routes_count += 1
      }
    }
    alternatives_count.push(routes_count - 1)
    matching_distance += model.path_distances[timestamp][candidate].to_double()
    if i > 0 {
      let (next_timestamp, _) = reconstructed[i - 1]
      trace_distance += @geo.great_circle_distance(
        trace_coordinates[timestamp],
        trace_coordinates[next_timestamp],
      )
    }
  }
  Some({
    indices,
    nodes,
    alternatives_count,
    confidence: confidence.call(
      Float::from_double(trace_distance),
      Float::from_double(matching_distance),
    ),
  })
}

///|
fn[Facade : @engine_datafacade.BaseDataFacade] map_matching_impl(
  facade : Facade,
  candidates_list : CandidateLists,
  trace_coordinates : ArrayView[@geo.Coordinate],
  trace_timestamps : ArrayView[UInt32],
  trace_gps_precision : ArrayView[Double?],
  allow_splitting : Bool,
  initialize_heaps : () -> Unit,
  network_distance : (
    @engine_types.PhantomNode,
    @engine_types.PhantomNode,
    @base.EdgeWeight,
  ) -> Double raise?,
) -> SubMatchingList raise? {
  let use_timestamps = trace_timestamps.length() > 1
  let median = if use_timestamps {
    median_sample_time(trace_timestamps).max(1U)
  } else {
    1U
  }
  let max_broken_time = median * MAX_BROKEN_STATES

  let default_emission = @map_matching.EmissionLogProbability(
    DEFAULT_GPS_PRECISION,
  )
  let emission_log_probabilities = Array::makei(candidates_list.length(), t => {
    let emission = if trace_gps_precision.is_empty() {
      default_emission
    } else {
      match trace_gps_precision[t] {
        Some(precision) => @map_matching.EmissionLogProbability(precision)
        None => default_emission
      }
    }
    candidates_list[t].map(candidate => emission.call(candidate.distance))
  })
  let model = @map_matching.HiddenMarkovModel(
    candidates_list, emission_log_probabilities,
  )
  let initial = model.initialize(0)
  if initial == @map_matching.INVALID_STATE {
    return []
  }
  initialize_heaps()

  let transition = @map_matching.TransitionLogProbability(MATCHING_BETA)
  let initial = initial.to_int()
  let mut breakage_begin = None
  let split_points = []
  let unbroken = Array(capacity=candidates_list.length())
  unbroken.push(initial)
  for t = initial + 1; t < candidates_list.length(); t = t + 1 {
    let previous = unbroken[unbroken.length() - 1]
    let step_time = if use_timestamps {
      trace_timestamps[t] - trace_timestamps[previous]
    } else {
      1U
    }
    let max_distance_delta = if use_timestamps {
      step_time.to_double() * facade.get_map_matching_max_speed()
    } else {
      MAX_DISTANCE_DELTA
    }
    let gap = if use_timestamps && allow_splitting {
      step_time > max_broken_time
    } else {
      (t - previous).reinterpret_as_uint() > MAX_BROKEN_STATES
    }

    if !gap {
      let trace_distance = @geo.great_circle_distance(
        trace_coordinates[previous],
        trace_coordinates[t],
      )
      // The search bound assumes a minimum speed of four meters per second.
      let weight_upper_bound = @base.to_alias(
        ((trace_distance + max_distance_delta) /
        4.0 *
        facade.get_weight_multiplier()).to_int(),
      )
      update_match_states(
        model, previous, t, trace_distance, max_distance_delta, weight_upper_bound,
        transition, network_distance,
      )
      if model.breakage[t] {
        breakage_begin = Some(breakage_begin.unwrap_or(t).min(t))
        ignore(unbroken.pop())
      } else {
        unbroken.push(t)
      }
    }

    if unbroken.is_empty() || gap {
      let split = breakage_begin.unwrap_or(t)
      breakage_begin = None
      split_points.push(split)
      model.clear(split)
      let new_start = model.initialize(split)
      if new_start == @map_matching.INVALID_STATE {
        break
      }
      let new_start = new_start.to_int()
      unbroken.clear()
      unbroken.push(new_start)
      // Recovery may restart before the current observation.
      continue new_start + 1
    }
  }
  if !unbroken.is_empty() {
    split_points.push(unbroken[unbroken.length() - 1] + 1)
  }

  let confidence = @map_matching.MatchingConfidence()
  let sub_matchings = []
  let mut begin = initial
  for end in split_points {
    if reconstruct_sub_matching(
        model, trace_coordinates, begin, end, confidence,
      )
      is Some(matching) {
      sub_matchings.push(matching)
    }
    begin = end
  }
  sub_matchings
}

///|
/// Matches a GPS trace against candidates using contraction hierarchies.
/// Supply one candidate list per coordinate and either an empty array or one
/// entry per coordinate for timestamps and GPS precision.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.CHAlgorithmDataFacade,
] map_matching_ch(
  engine_working_data : @engine_types.CHSearchEngineData,
  facade : Facade,
  candidates_list : CandidateLists,
  trace_coordinates : ArrayView[@geo.Coordinate],
  trace_timestamps : ArrayView[UInt32],
  trace_gps_precision : ArrayView[Double?],
  allow_splitting : Bool,
) -> SubMatchingList raise @base.Exception {
  map_matching_impl(
    facade,
    candidates_list,
    trace_coordinates,
    trace_timestamps,
    trace_gps_precision,
    allow_splitting,
    () => {
      engine_working_data.initialize_or_clear_map_matching_thread_local_storage(
        @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(facade).reinterpret_as_int(),
      )
    },
    (source, target, weight_upper_bound) => {
      get_network_distance_ch(
        engine_working_data,
        facade,
        engine_working_data.map_matching_forward_heap_1.unwrap(),
        engine_working_data.map_matching_reverse_heap_1.unwrap(),
        source,
        target,
        weight_upper_bound~,
      )
    },
  )
}

///|
/// Matches a GPS trace against candidates using multi-level Dijkstra.
/// Supply one candidate list per coordinate and either an empty array or one
/// entry per coordinate for timestamps and GPS precision.
pub fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
] map_matching_mld(
  engine_working_data : @engine_types.MLDSearchEngineData,
  facade : Facade,
  candidates_list : CandidateLists,
  trace_coordinates : ArrayView[@geo.Coordinate],
  trace_timestamps : ArrayView[UInt32],
  trace_gps_precision : ArrayView[Double?],
  allow_splitting : Bool,
) -> SubMatchingList {
  map_matching_impl(
    facade,
    candidates_list,
    trace_coordinates,
    trace_timestamps,
    trace_gps_precision,
    allow_splitting,
    () => {
      let nodes = @engine_datafacade.AlgorithmDataFacade::get_number_of_nodes(
        facade,
      ).reinterpret_as_int()
      let border_nodes = (@engine_datafacade.MLDAlgorithmDataFacade::get_max_border_node_id(
        facade,
      ) +
      1U).reinterpret_as_int()
      engine_working_data.initialize_or_clear_map_matching_thread_local_storage(
        nodes, border_nodes,
      )
    },
    (source, target, weight_upper_bound) => {
      get_network_distance_mld_map_matching(
        engine_working_data,
        facade,
        engine_working_data.map_matching_forward_heap_1.unwrap(),
        engine_working_data.map_matching_reverse_heap_1.unwrap(),
        source,
        target,
        weight_upper_bound~,
      )
    },
  )
}
