// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/cell_metric.hpp

///|
pub type Vector[T] = @base.VectorView[T]

///|
pub(all) struct CellMetricImpl {
  mut weights : @base.VectorView[@base.EdgeWeight]
  mut durations : @base.VectorView[@base.EdgeDuration]
  mut distances : @base.VectorView[@base.EdgeDistance]
  priv mut weights_storage : Array[@base.EdgeWeight]
  priv mut durations_storage : Array[@base.EdgeDuration]
  priv mut distances_storage : Array[@base.EdgeDistance]
}

///|
pub type CellMetric = CellMetricImpl

///|
fn[T] copy_metric_vector(vector : @base.Vector[T]) -> Array[T] {
  vector.view().data().to_owned()
}

///|
/// Build an owning metric by copying each input vector.
pub fn CellMetricImpl::new(
  weights~ : @base.Vector[@base.EdgeWeight] = @base.Vector::new(),
  durations~ : @base.Vector[@base.EdgeDuration] = @base.Vector::new(),
  distances~ : @base.Vector[@base.EdgeDistance] = @base.Vector::new(),
) -> CellMetricImpl {
  let weights_storage = copy_metric_vector(weights)
  let durations_storage = copy_metric_vector(durations)
  let distances_storage = copy_metric_vector(distances)
  {
    weights: @base.VectorView::new(weights_storage),
    durations: @base.VectorView::new(durations_storage),
    distances: @base.VectorView::new(distances_storage),
    weights_storage,
    durations_storage,
    distances_storage,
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
  self.weights_storage = copy_metric_vector(weights)
  self.weights.reset_all(self.weights_storage, self.weights_storage.length())
}

///|
pub fn CellMetricImpl::set_durations(
  self : CellMetricImpl,
  durations : @base.Vector[@base.EdgeDuration],
) -> Unit {
  self.durations_storage = copy_metric_vector(durations)
  self.durations.reset_all(
    self.durations_storage,
    self.durations_storage.length(),
  )
}

///|
pub fn CellMetricImpl::set_distances(
  self : CellMetricImpl,
  distances : @base.Vector[@base.EdgeDistance],
) -> Unit {
  self.distances_storage = copy_metric_vector(distances)
  self.distances.reset_all(
    self.distances_storage,
    self.distances_storage.length(),
  )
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
