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

  let direct = data.get_directional_view(1U, false).unwrap()
  assert_eq(direct.node_count(), 3)
  assert_eq(direct.segment_count(), 2)
  assert_eq([0, 1, 2].map(index => direct.node(index)), [201U, 102U, 203U])
  assert_eq([0, 1].map(index => direct.weight(index).value()), [112U, 13U])
  assert_eq([0, 1].map(index => direct.duration(index).value()), [32U, 133U])
  assert_eq([0, 1].map(index => direct.datasource(index)), [152, 53])

  let reverse = data.get_directional_view(1U, true).unwrap()
  assert_eq([0, 1, 2].map(index => reverse.node(index)), [203U, 102U, 201U])
  assert_eq([0, 1].map(index => reverse.weight(index).value()), [122U, 21U])
  assert_eq([0, 1].map(index => reverse.duration(index).value()), [42U, 141U])
  assert_eq([0, 1].map(index => reverse.datasource(index)), [162, 61])
}

///|
test "directional views preserve packed sentinels and reject incomplete storage" {
  let sentinel_weight = @base.to_alias((1U << @base.SEGMENT_WEIGHT_BITS) - 1U)
  let sentinel_duration = @base.to_alias(
    (1U << @base.SEGMENT_DURATION_BITS) - 1U,
  )
  let weights : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [
      sentinel_weight, sentinel_weight, sentinel_weight, sentinel_weight, sentinel_weight,
      sentinel_weight,
    ],
  )
  let durations : @model.SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [
      sentinel_duration, sentinel_duration, sentinel_duration, sentinel_duration,
      sentinel_duration, sentinel_duration,
    ],
  )
  let data = @model.SegmentDataContainerImpl::new(
    [0U, 3U, 6U],
    [10U, 11U, 12U, 20U, 21U, 22U],
    weights,
    weights,
    durations,
    durations,
    [7, 8, 9, 10, 11, 12],
    [17, 18, 19, 20, 21, 22],
  )
  let first = data.get_directional_view(0U, false).unwrap()
  assert_eq(first.node_count(), 3)
  assert_eq(first.segment_count(), 2)
  assert_eq([0, 1, 2].map(index => first.node(index)), [10U, 11U, 12U])
  assert_eq(first.weight(0).value(), sentinel_weight.value())
  assert_eq(first.duration(1).value(), sentinel_duration.value())
  assert_eq(first.datasource(1), 9)
  assert_true(data.get_directional_view(1U, false).unwrap().node(0) == 20U)

  let truncated = @model.SegmentDataContainerImpl::new(
    [0U, 3U],
    [10U, 11U, 12U],
    weights,
    weights,
    durations,
    durations,
    [7, 8],
    [17, 18],
  )
  assert_true(truncated.get_directional_view(0U, false) is None)

  let empty = @model.SegmentDataContainerImpl::new(
    [0U, 0U, 1U],
    [10U],
    weights,
    weights,
    durations,
    durations,
    [7],
    [17],
  )
  assert_true(empty.get_directional_view(0U, false) is None)
  let one_node = empty.get_directional_view(1U, false).unwrap()
  assert_eq(one_node.node_count(), 1)
  assert_eq(one_node.segment_count(), 0)
}

///|
test "directional view and old range share mutable packed storage" {
  let original : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [10U, 11U, 12U, 13U].map(@base.to_alias),
  )
  let data = @model.SegmentDataContainerImpl::new(
    [0U, 1U, 4U],
    [100U, 101U, 102U, 103U],
    original,
    original,
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_DURATION_BITS,
      [20U, 21U, 22U, 23U].map(@base.to_alias),
    ),
    @ds.PackedVector::from_array(
      width=@base.SEGMENT_DURATION_BITS,
      [30U, 31U, 32U, 33U].map(@base.to_alias),
    ),
    [1, 2, 3, 4],
    [5, 6, 7, 8],
  )
  let old_range = data.get_forward_weights(1U)
  let old_view = data.get_directional_view(1U, false).unwrap()
  let current_range = data.get_forward_weights(1U)
  current_range[0] = @base.to_alias(92U)
  assert_eq(old_range.iter().map(value => value.value()).to_array(), [92U, 13U])
  assert_eq([0, 1].map(index => old_view.weight(index).value()), [92U, 13U])
  assert_eq(
    data.get_forward_weights(1U).iter().map(value => value.value()).to_array(),
    [92U, 13U],
  )
}
