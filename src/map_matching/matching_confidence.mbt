// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/map_matching/matching_confidence.hpp

///|
pub struct MatchingConfidence {
  priv classifier : BayesClassifier[Double]
}

///|
pub fn MatchingConfidence::MatchingConfidence() -> MatchingConfidence {
  // The distributions were fitted to manually classified traces.
  let positive = LaplaceDistribution(0.005986, 0.016646)
  let negative = LaplaceDistribution(0.054385, 0.458432)
  let classifier = BayesClassifier(
    fn(value) { positive.density(value) },
    fn(value) { negative.density(value) },
    0.696774,
  )
  { classifier, }
}

///|
pub fn MatchingConfidence::call(
  self : MatchingConfidence,
  trace_length : Float,
  matched_length : Float,
) -> Double {
  // The logarithms and their sum are rounded to Float before widening.
  let distance_feature = (-@math.lnf(trace_length) + @math.lnf(matched_length)).to_double()
  if !distance_feature.is_finite() {
    return 0.0
  }

  // Both density callbacks are total for the fixed distributions.
  let classification = try! self.classifier.classify(distance_feature)
  match classification {
    (POSITIVE, confidence) => confidence
    (NEGATIVE, confidence) => 1.0 - confidence
  }
}
