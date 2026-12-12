// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/map_matching/hidden_markov_model.hpp

///|
pub let log_2_pi : Double = @math.ln(2.0 * @math.PI)

///|
#alias(IMPOSSIBLE_LOG_PROB)
pub let impossible_log_prob : Double = @double.neg_infinity

///|
#alias(MINIMAL_LOG_PROB)
pub let minimal_log_prob : Double = @double.min_value

///|
pub const INVALID_STATE : UInt64 = @uint64.MAX_VALUE

///|
pub(all) struct EmissionLogProbability {
  mut sigma_z : Double
  mut log_sigma_z : Double
}

///|
pub fn EmissionLogProbability::EmissionLogProbability(
  sigma_z : Double,
) -> EmissionLogProbability {
  { sigma_z, log_sigma_z: @math.ln(sigma_z), }
}

///|
pub fn EmissionLogProbability::call(
  self : EmissionLogProbability,
  distance : Double,
) -> Double {
  -0.5 * (log_2_pi + distance / self.sigma_z * (distance / self.sigma_z)) -
  self.log_sigma_z
}

///|
pub(all) struct TransitionLogProbability {
  mut beta : Double
  mut log_beta : Double
}

///|
pub fn TransitionLogProbability::TransitionLogProbability(
  beta : Double,
) -> TransitionLogProbability {
  { beta, log_beta: @math.ln(beta), }
}

///|
pub fn TransitionLogProbability::call(
  self : TransitionLogProbability,
  distance : Double,
) -> Double {
  -self.log_beta - distance / self.beta
}

///|
pub(all) struct HiddenMarkovModel[CandidateT] {
  mut viterbi : Array[FixedArray[Double]]
  mut viterbi_reachable : Array[Array[Bool]]
  mut parents : Array[Array[(UInt32, UInt32)]]
  mut path_distances : Array[Array[Float]]
  mut pruned : Array[Array[Bool]]
  mut breakage : Array[Bool]
  candidates_list : Array[Array[CandidateT]]
  emission_log_probabilities : Array[Array[Double]]
}

///|
pub fn[CandidateT] HiddenMarkovModel::HiddenMarkovModel(
  candidates_list : Array[Array[CandidateT]],
  emission_log_probabilities : Array[Array[Double]],
) -> HiddenMarkovModel[CandidateT] {
  let viterbi = candidates_list.map(fn(candidates) {
    FixedArray::make(candidates.length(), impossible_log_prob)
  })
  let viterbi_reachable = candidates_list.map(fn(candidates) {
    Array::make(candidates.length(), false)
  })
  let parents = candidates_list.map(fn(candidates) {
    Array::make(candidates.length(), (0U, 0U))
  })
  let path_distances = candidates_list.map(fn(candidates) {
    Array::make(candidates.length(), 0.0F)
  })
  let pruned = candidates_list.map(fn(candidates) {
    Array::make(candidates.length(), true)
  })
  {
    viterbi,
    viterbi_reachable,
    parents,
    path_distances,
    pruned,
    breakage: Array::make(candidates_list.length(), true),
    candidates_list,
    emission_log_probabilities,
  }
}

///|
pub fn[CandidateT] HiddenMarkovModel::clear(
  self : HiddenMarkovModel[CandidateT],
  initial_timestamp : Int32,
) -> Unit {
  // The score, parent, distance, pruned and breakage arrays share a timestamp range.
  for timestamp in initial_timestamp..<self.viterbi.length() {
    self.viterbi[timestamp].fill(impossible_log_prob)
    self.viterbi_reachable[timestamp].fill(false)
    self.parents[timestamp].fill((0U, 0U))
    self.path_distances[timestamp].fill(0.0F)
    self.pruned[timestamp].fill(true)
  }
  for timestamp in initial_timestamp..<self.breakage.length() {
    self.breakage[timestamp] = true
  }
}

///|
pub fn[CandidateT] HiddenMarkovModel::initialize(
  self : HiddenMarkovModel[CandidateT],
  initial_timestamp : Int32,
) -> UInt64 {
  let num_points = self.candidates_list.length()
  // The initial timestamp must index a point in the trace.
  for timestamp in initial_timestamp..<num_points {
    for state in 0..<self.viterbi[timestamp].length() {
      let probability = self.emission_log_probabilities[timestamp][state]
      self.viterbi[timestamp][state] = probability
      self.parents[timestamp][state] = (
        timestamp.reinterpret_as_uint(),
        state.reinterpret_as_uint(),
      )
      self.pruned[timestamp][state] = probability < minimal_log_prob
      self.breakage[timestamp] = self.breakage[timestamp] &&
        self.pruned[timestamp][state]
    }
    // A viable state at the final timestamp still yields no starting state.
    if timestamp + 1 < num_points && !self.breakage[timestamp] {
      return timestamp.to_uint64()
    }
  }
  INVALID_STATE
}
