// MoonRoute infrastructure, no OSRM source.

///|
test "partition segment mapping preserves flags when updating a segment ID" {
  let path = "partition-segment-mapping-test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })

  let fixture = b"\x01\x00\x00\x80\x02\x00\x00\x00\x0a\x00\x00\x00\x0b\x00\x00\x00\x03\x80\x00\x00"
  let writer = @io.FileWriter::new(path, @io.HasNoFingerprint)
  writer.write_bytes(fixture[:])
  writer.close()

  let mapping : @platform.MappedFile[PartitionSegment] = @platform.mmap_file_readwrite(
    path,
  )
  let records = mapping.view()
  assert_eq(records.size(), 1)
  let segment = records[0].value
  assert_eq(segment.forward_segment_id.id, 1U)
  assert_true(segment.forward_segment_id.enabled)
  assert_eq(segment.reverse_segment_id.id, 2U)
  assert_false(segment.reverse_segment_id.enabled)
  assert_true(segment.is_startpoint)

  let segments = @base.VectorView::new([segment])
  renumber_edge_based_node_segments(segments, [1U, 0U][:])
  records[0] = { value: segments[0], }
  mapping.close()

  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer reader.close()
  assert_eq(reader.get_size(), 20L)
  assert_eq(
    reader.read_bytes(20),
    b"\x00\x00\x00\x80\x02\x00\x00\x00\x0a\x00\x00\x00\x0b\x00\x00\x00\x03\x80\x00\x00",
  )
}
