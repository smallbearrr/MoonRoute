// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/cell_metric.hpp

///|
pub type Vector[T] = @base.VectorView[T]

///|
pub(all) struct CellMetricImpl {
  mut weights : @base.VectorView[@base.EdgeWeight]
  mut durations : @base.VectorView[@base.EdgeDuration]
  mut distances : @base.VectorView[@base.EdgeDistance]
}

///|
pub type CellMetric = CellMetricImpl

///|
fn[T] copy_metric_vector(vector : @base.Vector[T]) -> @base.VectorView[T] {
  @base.VectorView::new(vector.view().data().to_owned())
}

///|
/// Build an owning metric by copying each input vector.
pub fn CellMetricImpl::new(
  weights~ : @base.Vector[@base.EdgeWeight] = @base.Vector::new(),
  durations~ : @base.Vector[@base.EdgeDuration] = @base.Vector::new(),
  distances~ : @base.Vector[@base.EdgeDistance] = @base.Vector::new(),
) -> CellMetricImpl {
  {
    weights: copy_metric_vector(weights),
    durations: copy_metric_vector(durations),
    distances: copy_metric_vector(distances),
  }
}

///|
pub fn CellMetricImpl::weights(
  self : CellMetricImpl,
) -> Vector[@base.EdgeWeight] {
  self.weights
}

///|
pub fn CellMetricImpl::durations(
  self : CellMetricImpl,
) -> Vector[@base.EdgeDuration] {
  self.durations
}

///|
pub fn CellMetricImpl::distances(
  self : CellMetricImpl,
) -> Vector[@base.EdgeDistance] {
  self.distances
}

///|
pub fn CellMetricImpl::set_weights(
  self : CellMetricImpl,
  weights : @base.Vector[@base.EdgeWeight],
) -> Unit {
  self.weights = copy_metric_vector(weights)
}

///|
pub fn CellMetricImpl::set_durations(
  self : CellMetricImpl,
  durations : @base.Vector[@base.EdgeDuration],
) -> Unit {
  self.durations = copy_metric_vector(durations)
}

///|
pub fn CellMetricImpl::set_distances(
  self : CellMetricImpl,
  distances : @base.Vector[@base.EdgeDistance],
) -> Unit {
  self.distances = copy_metric_vector(distances)
}

///|
pub(all) struct CellMetricView {
  mut weights : @base.VectorView[@base.EdgeWeight]
  mut durations : @base.VectorView[@base.EdgeDuration]
  mut distances : @base.VectorView[@base.EdgeDistance]
}

///|
/// Store the supplied view handles over their existing buffers.
pub fn CellMetricView::new(
  weights : @base.VectorView[@base.EdgeWeight],
  durations : @base.VectorView[@base.EdgeDuration],
  distances : @base.VectorView[@base.EdgeDistance],
) -> CellMetricView {
  { weights, durations, distances, }
}
