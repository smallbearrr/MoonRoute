// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/map_matching/bayes_classifier.hpp

///|
pub(all) struct NormalDistribution {
  mut mean : Double
  mut standard_deviation : Double
}

///|
pub fn NormalDistribution::NormalDistribution(
  mean : Double,
  standard_deviation : Double,
) -> NormalDistribution {
  { mean, standard_deviation, }
}

///|
pub fn NormalDistribution::density(
  self : NormalDistribution,
  value : Double,
) -> Double {
  let x = value - self.mean
  1.0 /
  ((2.0 * @math.PI).sqrt() * self.standard_deviation) *
  @math.exp(-x * x / (self.standard_deviation * self.standard_deviation))
}

///|
pub(all) struct LaplaceDistribution {
  mut location : Double
  mut scale : Double
}

///|
pub fn LaplaceDistribution::LaplaceDistribution(
  location : Double,
  scale : Double,
) -> LaplaceDistribution {
  { location, scale, }
}

///|
pub fn LaplaceDistribution::density(
  self : LaplaceDistribution,
  value : Double,
) -> Double {
  let x = (value - self.location).abs()
  1.0 / (2.0 * self.scale) * @math.exp(-x / self.scale)
}

///|
pub type Density[ValueT] = (ValueT) -> Double raise

///|
pub(all) enum ClassLabel {
  NEGATIVE
  POSITIVE
}

///|
pub type ClassificationT = (ClassLabel, Double)

///|
pub struct BayesClassifier[ValueT] {
  priv positive_density : Density[ValueT]
  priv negative_density : Density[ValueT]
  priv positive_apriori_probability : Double
  priv negative_apriori_probability : Double
}

///|
pub fn[ValueT] BayesClassifier::BayesClassifier(
  positive_density : Density[ValueT],
  negative_density : Density[ValueT],
  positive_apriori_probability : Double,
) -> BayesClassifier[ValueT] {
  {
    positive_density,
    negative_density,
    positive_apriori_probability,
    negative_apriori_probability: 1.0 - positive_apriori_probability,
  }
}

///|
pub fn[ValueT] BayesClassifier::classify(
  self : BayesClassifier[ValueT],
  value : ValueT,
) -> ClassificationT raise {
  let positive_postpriori = self.positive_apriori_probability *
    (self.positive_density)(value)
  let negative_postpriori = self.negative_apriori_probability *
    (self.negative_density)(value)
  let norm = positive_postpriori + negative_postpriori
  if positive_postpriori > negative_postpriori {
    (ClassLabel::POSITIVE, positive_postpriori / norm)
  } else {
    (ClassLabel::NEGATIVE, negative_postpriori / norm)
  }
}
