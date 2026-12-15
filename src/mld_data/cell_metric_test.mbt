// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/cell_metric.hpp

///|
test "cell data buffer encoding preserves its fixed archive bytes" {
  let value = @mld_data.CellData::new()
  value.value_offset = 0x0102030405060708UL
  value.source_boundary_offset = 0x1112131415161718UL
  value.destination_boundary_offset = 0x2122232425262728UL
  value.num_source_nodes = 0x31323334U
  value.num_destination_nodes = 0x41424344U
  let buffer = @buffer.Buffer()
  @io.Bytewise::encode(value, buffer, Some(32))
  let bytes = buffer.to_bytes()
  assert_eq(bytes, @io.Bytewise::to_bytes(value))
  let decoded : @mld_data.CellData = @io.Bytewise::from_bytes(bytes[:])
  assert_eq(@io.Bytewise::to_bytes(decoded), bytes)
}

///|
test "owning cell metrics copy vectors at construction and replacement" {
  let weights = @base.Vector::new(data=[@base.to_alias(10)])
  let durations = @base.Vector::new(data=[@base.to_alias(11)])
  let distances = @base.Vector::new(data=[@base.to_alias(12.0F)])
  let metric = @mld_data.CellMetric::new(weights~, durations~, distances~)
  weights[0] = @base.to_alias(20)
  durations[0] = @base.to_alias(21)
  distances[0] = @base.to_alias(22.0F)
  assert_eq(@base.from_alias(metric.weights()[0]), 10)
  assert_eq(@base.from_alias(metric.durations()[0]), 11)
  assert_eq(@base.from_alias(metric.distances()[0]), 12.0F)

  weights[0] = @base.to_alias(30)
  durations[0] = @base.to_alias(31)
  distances[0] = @base.to_alias(32.0F)
  metric.set_weights(weights)
  metric.set_durations(durations)
  metric.set_distances(distances)
  weights[0] = @base.to_alias(40)
  durations[0] = @base.to_alias(41)
  distances[0] = @base.to_alias(42.0F)
  assert_eq(@base.from_alias(metric.weights()[0]), 30)
  assert_eq(@base.from_alias(metric.durations()[0]), 31)
  assert_eq(@base.from_alias(metric.distances()[0]), 32.0F)

  metric.weights()[0] = @base.to_alias(50)
  assert_eq(@base.from_alias(metric.weights()[0]), 50)
  assert_eq(@base.from_alias(weights[0]), 40)
}

///|
test "cell metric views write through after construction and replacement" {
  let first : Array[@base.EdgeWeight] = [@base.to_alias(10)]
  let durations : Array[@base.EdgeDuration] = [@base.to_alias(11)]
  let distances : Array[@base.EdgeDistance] = [@base.to_alias(12.0F)]
  let metric = @mld_data.CellMetricView::new(
    @base.VectorView::new(first),
    @base.VectorView::new(durations),
    @base.VectorView::new(distances),
  )
  let replacement : Array[@base.EdgeWeight] = [
    @base.to_alias(99),
    @base.to_alias(10),
  ]
  metric.weights[0] = @base.to_alias(20)
  metric.durations[0] = @base.to_alias(21)
  metric.distances[0] = @base.to_alias(22.0F)
  assert_eq(@base.from_alias(first[0]), 20)
  assert_eq(@base.from_alias(durations[0]), 21)
  assert_eq(@base.from_alias(distances[0]), 22.0F)
  assert_eq(@base.from_alias(replacement[1]), 10)

  metric.weights = @base.VectorView::new(replacement, offset=1, length=1)
  metric.weights[0] = @base.to_alias(30)
  assert_eq(@base.from_alias(metric.weights[0]), 30)
  assert_eq(@base.from_alias(replacement[0]), 99)
  assert_eq(@base.from_alias(replacement[1]), 30)
  assert_eq(@base.from_alias(first[0]), 20)
}

///|
test "cell metric view keeps write-through access after shrinking" {
  let weights : Array[@base.EdgeWeight] = [
    @base.to_alias(10),
    @base.to_alias(20),
  ]
  let metric = @mld_data.CellMetricView::new(
    @base.VectorView::new(weights),
    @base.VectorView::new([]),
    @base.VectorView::new([]),
  )

  metric.weights.resize(1)
  assert_eq(metric.weights.size(), 1)
  metric.weights[0] = @base.to_alias(30)
  assert_eq(@base.from_alias(weights[0]), 30)
  assert_eq(@base.from_alias(weights[1]), 20)

  try {
    metric.weights.resize(2)
    fail("expected the shortened view to reject growth")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "Trying to resize a view to a larger size.")
    _ => fail("expected a vector view resize exception")
  }
  assert_eq(metric.weights.size(), 1)
}
