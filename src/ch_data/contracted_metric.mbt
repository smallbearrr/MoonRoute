// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contracted_metric.hpp

///|
/// An owning contracted graph and its edge filters.
pub(all) struct ContractedMetric {
  mut graph : QueryGraph
  mut edge_filter : @base.Vector[@base.Vector[Bool]]
}

///|
/// A contracted graph and edge filters backed by shared views.
pub(all) struct ContractedMetricView {
  mut graph : QueryGraphView
  mut edge_filter : @base.Vector[@base.VectorView[Bool]]
}
