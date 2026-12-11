// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/segment_data_container.hpp

///|
test "directional segment ranges write through to their backing storage" {
  let forward_weights : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [10U, 11U, 12U, 13U].map(@base.to_alias),
  )
  let reverse_weights : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [20U, 21U, 22U, 23U].map(@base.to_alias),
  )
  let forward_durations : @model.SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [30U, 31U, 32U, 33U].map(@base.to_alias),
  )
  let reverse_durations : @model.SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [40U, 41U, 42U, 43U].map(@base.to_alias),
  )
  let forward_sources : Array[Byte] = [50, 51, 52, 53]
  let reverse_sources : Array[Byte] = [60, 61, 62, 63]
  let data = @model.SegmentDataContainerImpl::new(
    [0U, 1U, 4U],
    [100U, 101U, 102U, 103U],
    forward_weights,
    reverse_weights,
    forward_durations,
    reverse_durations,
    forward_sources,
    reverse_sources,
  )

  let geometry = data.get_forward_geometry(1U)
  let reversed_geometry = data.get_reverse_geometry(1U)
  assert_eq(geometry.iter().to_array(), [101U, 102U, 103U])
  assert_eq(reversed_geometry.iter().to_array(), [103U, 102U, 101U])
  geometry[0] = 201U
  reversed_geometry[0] = 203U
  assert_eq(reversed_geometry[2], 201U)
  assert_eq(geometry[2], 203U)
  assert_eq(data.get_forward_geometry(0U)[0], 100U)

  let fwd_weights = data.get_forward_weights(1U)
  let rev_weights = data.get_reverse_weights(1U)
  assert_eq(fwd_weights.iter().map(value => value.value()).to_array(), [
    12U, 13U,
  ])
  assert_eq(rev_weights.iter().map(value => value.value()).to_array(), [
    22U, 21U,
  ])
  fwd_weights[0] = @base.to_alias(112U)
  rev_weights[0] = @base.to_alias(122U)
  assert_eq(data.get_forward_weights(1U)[0].value(), 112U)
  assert_eq(data.get_reverse_weights(1U)[0].value(), 122U)
  assert_eq(forward_weights[1].value(), 11U)
  assert_eq(reverse_weights[3].value(), 23U)

  let fwd_durations = data.get_forward_durations(1U)
  let rev_durations = data.get_reverse_durations(1U)
  assert_eq(fwd_durations.iter().map(value => value.value()).to_array(), [
    32U, 33U,
  ])
  assert_eq(rev_durations.iter().map(value => value.value()).to_array(), [
    42U, 41U,
  ])
  fwd_durations[1] = @base.to_alias(133U)
  rev_durations[1] = @base.to_alias(141U)
  assert_eq(data.get_forward_durations(1U)[1].value(), 133U)
  assert_eq(data.get_reverse_durations(1U)[1].value(), 141U)
  assert_eq(forward_durations[1].value(), 31U)
  assert_eq(reverse_durations[3].value(), 43U)

  let fwd_sources = data.get_forward_datasources(1U)
  let rev_sources = data.get_reverse_datasources(1U)
  assert_eq(fwd_sources.iter().to_array(), [52, 53])
  assert_eq(rev_sources.iter().to_array(), [62, 61])
  fwd_sources[0] = 152
  rev_sources[0] = 162
  assert_eq(data.get_forward_datasources(1U)[0], b'\x98')
  assert_eq(data.get_reverse_datasources(1U)[0], b'\xa2')
  assert_eq(forward_sources, [50, 51, 152, 53])
  assert_eq(reverse_sources, [60, 61, 162, 63])

  assert_eq(data.get_forward_weights(0U).length(), 0)
  assert_eq(data.get_reverse_weights(0U).length(), 0)
  assert_eq(data.get_reverse_datasources(0U).iter().to_array(), [])
}
