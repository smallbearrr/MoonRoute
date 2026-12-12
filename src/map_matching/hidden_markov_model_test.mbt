///|
test "hidden Markov model initializes single and empty candidate rows" {
  let single = @map_matching.HiddenMarkovModel::HiddenMarkovModel([[1]], [[0.0]])
  assert_eq(single.viterbi.length(), 1)
  assert_eq(single.viterbi[0].length(), 1)
  assert_true(single.viterbi[0][0].is_inf() && single.viterbi[0][0] < 0.0)
  assert_eq(single.pruned, [[true]])
  assert_eq(single.breakage, [true])

  let candidates = [[1], [], [2, 3]]
  let emissions = [[0.0], [], [-1.0, -2.0]]
  let model = @map_matching.HiddenMarkovModel::HiddenMarkovModel(
    candidates, emissions,
  )
  assert_eq(model.viterbi.map(row => row.length()), [1, 0, 2])
  for row in model.viterbi {
    for score in row {
      assert_true(score.is_inf() && score < 0.0)
    }
  }
  assert_eq(model.viterbi_reachable, [[false], [], [false, false]])
  assert_eq(model.parents, [[(0U, 0U)], [], [(0U, 0U), (0U, 0U)]])
  assert_eq(model.path_distances, [[0.0F], [], [0.0F, 0.0F]])
  assert_eq(model.pruned, [[true], [], [true, true]])
  assert_eq(model.breakage, [true, true, true])
  assert_eq(model.candidates_list, candidates)
  assert_eq(model.emission_log_probabilities, emissions)

  assert_eq(model.initialize(0), 0UL)
  assert_eq(model.viterbi[0][0], 0.0)
  assert_eq(model.pruned, [[false], [], [true, true]])
  assert_eq(model.breakage, [false, true, true])
  model.clear(0)
  assert_true(model.viterbi[0][0].is_inf() && model.viterbi[0][0] < 0.0)
  assert_eq(model.pruned, [[true], [], [true, true]])
  assert_eq(model.breakage, [true, true, true])
}
