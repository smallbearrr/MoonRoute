// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/serialization.hpp

///|
test "extractor archives fill existing bearing, segment and string table buffers" {
  let path = "extractor-views.test.tar"
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)

  let bearings = @model.IntersectionBearingsContainer::from_arrays(
    [90, 270],
    [0U],
    @ds.RangeTable::new([2U]),
  )
  @model.write_intersection_bearings(writer, "/bearings", bearings)

  let fwd_weights : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [@base.invalid_segment_weight, @base.to_alias(11U)],
  )
  let rev_weights : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [@base.to_alias(12U), @base.invalid_segment_weight],
  )
  let fwd_durations : @model.SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [@base.invalid_segment_duration, @base.to_alias(21U)],
  )
  let rev_durations : @model.SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [@base.to_alias(22U), @base.invalid_segment_duration],
  )
  let segment = @model.SegmentDataContainer::new(
    [0U, 2U],
    [7U, 8U],
    fwd_weights,
    rev_weights,
    fwd_durations,
    rev_durations,
    [0, 1],
    [2, 0],
  )
  @model.write_segment_data(writer, "/segment", segment)

  let table = @model.StringTable::new(
    @ds.IndexedData::new([0U, 4U], b"Main".to_array()),
  )
  @model.write_string_table(writer, "/strings", table)
  writer.finish()

  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let bearing_values : Array[UInt16] = [0, 0, 999]
  let classes = [999U, 999U]
  let offsets = [999U, 999U]
  let diff_blocks : Array[Array[Byte]] = [
    Array::make(16, 99),
    Array::make(16, 99),
  ]
  let range = @ds.RangeTable::new_encoded(
    block_size=16,
    offsets,
    diff_blocks,
    0U,
  )
  let bearing_view : @model.IntersectionBearingsView = @model.IntersectionBearingsContainer::from_arrays(
    bearing_values, classes, range,
  )
  @model.read_intersection_bearings_into(reader, "/bearings", bearing_view)
  assert_eq(bearing_values, [90, 270, 999])
  assert_eq(classes, [0U, 999U])
  assert_eq(offsets, [0U, 999U])
  assert_eq(diff_blocks[0][0], 2)
  assert_eq(diff_blocks[1][0], 99)
  assert_eq(bearing_view.get_bearing_class(0U).getAvailableBearings(), [90, 270])

  let index = [999U, 999U, 999U]
  let nodes = [999U, 999U, 999U]
  let forward = Array::make(24, 123UL)
  let reverse = Array::make(24, 123UL)
  let forward_time = Array::make(24, 123UL)
  let reverse_time = Array::make(24, 123UL)
  let forward_sources : Array[Byte] = [99, 99, 99]
  let reverse_sources : Array[Byte] = [99, 99, 99]
  let segment_view : @model.SegmentDataView = @model.SegmentDataContainer::new(
    index,
    nodes,
    @ds.PackedVector::new_view(
      width=@base.SEGMENT_WEIGHT_BITS,
      forward,
      64,
      offset=1,
      length=22,
    ),
    @ds.PackedVector::new_view(
      width=@base.SEGMENT_WEIGHT_BITS,
      reverse,
      64,
      offset=1,
      length=22,
    ),
    @ds.PackedVector::new_view(
      width=@base.SEGMENT_DURATION_BITS,
      forward_time,
      64,
      offset=1,
      length=22,
    ),
    @ds.PackedVector::new_view(
      width=@base.SEGMENT_DURATION_BITS,
      reverse_time,
      64,
      offset=1,
      length=22,
    ),
    forward_sources,
    reverse_sources,
  )
  @model.read_segment_data_into(reader, "/segment", segment_view)
  assert_eq(index, [0U, 2U, 999U])
  assert_eq(nodes, [7U, 8U, 999U])
  assert_eq(forward_sources, [0, 1, 99])
  assert_eq(reverse_sources, [2, 0, 99])
  assert_eq(forward[0], 123UL)
  assert_eq(forward[23], 123UL)
  assert_true(forward[1] != 123UL)
  assert_eq(segment_view.get_number_of_geometries(), 1)
  assert_eq(segment_view.get_number_of_segments(), 2)
  assert_eq(segment_view.get_forward_weights(0U)[0].value(), 11U)
  assert_eq(segment_view.get_reverse_weights(0U)[0].value(), 12U)
  assert_eq(segment_view.get_forward_durations(0U)[0].value(), 21U)
  assert_eq(segment_view.get_reverse_durations(0U)[0].value(), 22U)

  let blocks : Array[@ds.BlockReference] = Array::make(3, {
    offset: 99U,
    descriptor: 99U,
  })
  let values : Array[Byte] = Array::make(80, 99)
  let block_view = @base.VectorView::new(blocks, offset=1)
  let value_view = @base.VectorView::new(values, offset=1)
  let string_view : @model.StringTableView = @model.StringTable::from_view(
    @ds.IndexedDataView::from_views(block_view, value_view),
  )
  @model.read_string_table_into(reader, "/strings", string_view)
  assert_eq(string_view.get_name_for_id(0U), "Main")
  assert_eq(blocks[0].offset, 99U)
  assert_eq(blocks[1].offset, 0U)
  assert_eq(blocks[2].offset, 99U)
  assert_eq(values[0], 99)
  assert_eq(values[1], 4)
  assert_eq(values[2], b'M')
  assert_eq(values[6], 99)

  let copy_path = "extractor-view-copy.test.tar"
  let copy_writer = @io.TarFileWriter::new(copy_path, @io.GenerateFingerprint)
  @model.write_intersection_bearings(copy_writer, "/bearings", bearing_view)
  @model.write_segment_data(copy_writer, "/segment", segment_view)
  @model.write_string_table(copy_writer, "/strings", string_view)
  copy_writer.finish()
  let copy_reader = @io.TarFileReader::new(copy_path, @io.VerifyFingerprint)
  defer (copy_reader.close() catch { _ => () })
  for entry in reader.list() {
    assert_eq(
      copy_reader.read_entry_bytes(entry.name),
      reader.read_entry_bytes(entry.name),
    )
  }

  let too_few_values : Array[UInt16] = [99]
  let unchanged_classes = [999U]
  let small_view : @model.IntersectionBearingsView = @model.IntersectionBearingsContainer::from_arrays(
    too_few_values, unchanged_classes, range,
  )
  let rejected = try {
    @model.read_intersection_bearings_into(reader, "/bearings", small_view)
    false
  } catch {
    @base.Exception(_) => true
    error => raise error
  }
  assert_true(rejected)
  assert_eq(too_few_values, [99])
  assert_eq(unchanged_classes, [999U])

  values[2] = b'R'
  assert_eq(string_view.get_name_for_id(0U), "Rain")
}
