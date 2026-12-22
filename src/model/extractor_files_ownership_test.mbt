// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/files.hpp

///|
fn read_test_archive_bytes(path : String) -> Bytes raise {
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  reader.read_bytes(reader.get_size().to_int())
}

///|
fn check_extractor_archive_writers(
  prefix : String,
  write_seed : (String) -> Unit raise,
  rewrite_container : (String, String) -> Unit raise,
  rewrite_view : (String, String) -> Unit raise,
) -> Unit raise {
  let seed_path = prefix + ".seed.tar"
  let container_path = prefix + ".container.tar"
  let view_path = prefix + ".view.tar"
  defer (@sys.fileio_remove(seed_path) catch { _ => () })
  defer (@sys.fileio_remove(container_path) catch { _ => () })
  defer (@sys.fileio_remove(view_path) catch { _ => () })
  write_seed(seed_path)
  rewrite_container(seed_path, container_path)
  rewrite_view(seed_path, view_path)
  let expected = read_test_archive_bytes(seed_path)
  assert_true(read_test_archive_bytes(container_path) == expected)
  assert_true(read_test_archive_bytes(view_path) == expected)
}

///|
test "intersection files accept containers and views" {
  check_extractor_archive_writers(
    "intersection-ownership",
    path => {
      let bearings = @model.IntersectionBearingsContainer::from_arrays(
        [90, 270],
        [0U],
        @ds.RangeTable::new([2U]),
      )
      let entry = @model.EntryClass::EntryClass()
      assert_true(entry.activate(1U))
      @model.write_intersections(path, bearings, [entry])
    },
    (seed, output) => {
      let (bearings, entries) = @model.read_intersections(seed)
      assert_eq(bearings.get_bearing_class(0U).getAvailableBearings(), [90, 270])
      assert_true(entries[0].allowsEntry(1U))
      @model.write_intersections(output, bearings, entries)
    },
    (seed, output) => {
      let values : Array[UInt16] = [0, 0, 999]
      let bearings : @model.IntersectionBearingsView = @model.IntersectionBearingsContainer::from_arrays(
        values,
        [0U, 0U],
        @ds.RangeTable::new([3U]),
      )
      let entries = @model.read_intersections_into(seed, bearings)
      assert_eq(values, [90, 270, 999])
      @model.write_intersections_view(output, bearings, entries)
    },
  )
}

///|
test "node files accept packed ID containers and views" {
  let coordinate = @geo.Coordinate::new(
    @geo.FixedLongitude(123),
    @geo.FixedLatitude(-456),
  )
  check_extractor_archive_writers(
    "node-ownership",
    path => {
      let ids = @model.PackedOSMIDs::new()
      ids.push_back(@base.to_alias(42UL))
      @model.write_nodes(path, [coordinate], ids)
    },
    (seed, output) => {
      let (coordinates, ids) = @model.read_nodes(seed)
      assert_eq(coordinates, [coordinate])
      assert_eq(ids.size(), 1)
      assert_eq(ids[0].value(), 42UL)
      @model.write_nodes(output, coordinates, ids)
    },
    (seed, output) => {
      let other = @geo.Coordinate::new(
        @geo.FixedLongitude(999),
        @geo.FixedLatitude(999),
      )
      let coordinates = [other, other, other]
      let coordinate_view = @base.VectorView::new(coordinates, offset=1)
      let storage = @model.PackedOSMIDs::new()
      storage.push_back(@base.to_alias(8UL))
      storage.push_back(@base.to_alias(9UL))
      let ids = storage.view()
      @model.read_nodes_into(seed, coordinate_view, ids)
      assert_eq(coordinates, [other, coordinate, other])
      assert_eq(ids.size(), 1)
      assert_eq(storage.size(), 2)
      assert_eq(storage[0].value(), 42UL)
      @model.write_nodes_view(output, coordinate_view.data(), ids)
    },
  )
}

///|
fn segment_archive_fixture(
  index : Array[UInt32],
  nodes : Array[UInt32],
  forward_sources : Array[Byte],
  reverse_sources : Array[Byte],
) -> @model.SegmentDataContainer raise {
  @model.SegmentDataContainer::new(
    index,
    nodes,
    @ds.PackedVector::from_array(width=@base.SEGMENT_WEIGHT_BITS, [
      @base.invalid_segment_weight,
      @base.to_alias(11U),
    ]),
    @ds.PackedVector::from_array(width=@base.SEGMENT_WEIGHT_BITS, [
      @base.to_alias(12U),
      @base.invalid_segment_weight,
    ]),
    @ds.PackedVector::from_array(width=@base.SEGMENT_DURATION_BITS, [
      @base.invalid_segment_duration,
      @base.to_alias(21U),
    ]),
    @ds.PackedVector::from_array(width=@base.SEGMENT_DURATION_BITS, [
      @base.to_alias(22U),
      @base.invalid_segment_duration,
    ]),
    forward_sources,
    reverse_sources,
  )
}

///|
test "segment data files accept containers and views" {
  check_extractor_archive_writers(
    "segment-ownership",
    path => {
      @model.write_segment_data_file(
        path,
        segment_archive_fixture([0U, 2U], [7U, 8U], [0, 1], [2, 0]),
      )
    },
    (seed, output) => {
      let data = @model.read_segment_data_file(seed)
      assert_eq(data.get_number_of_geometries(), 1)
      assert_eq(data.get_forward_weights(0U)[0].value(), 11U)
      assert_eq(data.get_reverse_durations(0U)[0].value(), 22U)
      @model.write_segment_data_file(output, data)
    },
    (seed, output) => {
      let nodes = [0U, 0U, 999U]
      let view : @model.SegmentDataView = segment_archive_fixture(
        [0U, 0U, 999U],
        nodes,
        [0, 0, 99],
        [0, 0, 99],
      )
      @model.read_segment_data_file_into(seed, view)
      assert_eq(nodes, [7U, 8U, 999U])
      let direct = view.get_directional_view(0U, false).unwrap()
      assert_eq(direct.node_count(), 2)
      assert_eq(direct.segment_count(), 1)
      assert_true(view.get_directional_view(1U, false) is None)
      @model.write_segment_data_file_view(output, view)
    },
  )
}

///|
test "name files accept string table containers and views" {
  check_extractor_archive_writers(
    "names-ownership",
    path => {
      let table = @model.StringTable::new(
        @ds.IndexedData::new([0U, 4U], b"Main".to_array()),
      )
      @model.write_names(path, table)
    },
    (seed, output) => {
      let table = @model.read_names(seed)
      assert_eq(table.get_name_for_id(0U), "Main")
      @model.write_names(output, table)
    },
    (seed, output) => {
      let blocks : Array[@ds.BlockReference] = Array::make(2, {
        offset: 99U,
        descriptor: 99U,
      })
      let values : Array[Byte] = Array::make(8, 99)
      let view = @model.StringTable::from_view(
        @ds.IndexedDataView::from_views(
          @base.VectorView::new(blocks, offset=1),
          @base.VectorView::new(values, offset=1),
        ),
      )
      @model.read_names_into(seed, view)
      assert_eq(view.get_name_for_id(0U), "Main")
      assert_eq(values[0], 99)
      assert_eq(values[2], b'M')
      @model.write_names_view(output, view)
    },
  )
}

///|
test "node data files accept containers, views and external containers" {
  let node : @model.EdgeBasedNode = {
    geometry_id: @base.GeometryID::new(73U, true),
    component_id: { id: 8U, is_tiny: false, },
    annotation_id: 0U,
    segregated: true,
  }
  let annotation : @model.NodeBasedEdgeAnnotation = {
    string_view_id: 42U,
    lane_description_id: 12,
    classes: 3,
    travel_mode: @model.TRAVEL_MODE_CYCLING,
    is_left_hand_driving: true,
  }
  let external_path = "node-data-ownership.external.tar"
  defer (@sys.fileio_remove(external_path) catch { _ => () })
  check_extractor_archive_writers(
    "node-data-ownership",
    path => {
      @model.write_node_data(
        path,
        @model.EdgeBasedNodeDataContainer::from_arrays([node], [annotation]),
      )
    },
    (seed, output) => {
      let data = @model.read_node_data(seed)
      assert_eq(data.get_geometry_id(0U).id, 73U)
      assert_eq(data.get_name_id(0U), 42U)
      @model.write_node_data(output, data)
      let external = @model.read_node_data_external(seed)
      assert_eq(external.get_name_id(0U), 42U)
      @model.write_node_data_external(external_path, external)
      assert_true(
        read_test_archive_bytes(external_path) ==
        read_test_archive_bytes(output),
      )
    },
    (seed, output) => {
      let other_node = {
        ..node,
        geometry_id: @base.GeometryID::new(99U, false),
      }
      let other_annotation = { ..annotation, string_view_id: 99U, }
      let nodes = [other_node, other_node]
      let annotations = [other_annotation, other_annotation]
      let view = @model.EdgeBasedNodeDataView::new(nodes, annotations)
      @model.read_node_data_into(seed, view)
      assert_eq(view.number_of_nodes(), 1U)
      assert_eq(view.number_of_annotations(), 1U)
      assert_eq(nodes[0].geometry_id.id, 73U)
      assert_eq(nodes[1].geometry_id.id, 99U)
      assert_eq(annotations[0].string_view_id, 42U)
      assert_eq(annotations[1].string_view_id, 99U)
      @model.write_node_data_view(output, view)
    },
  )
}

///|
struct RamIndexTestEdge(Byte)

///|
impl @ds.RTreeEdgeData for RamIndexTestEdge with fn endpoints(_) {
  (0U, 1U)
}

///|
impl @ds.RTreeEdgeData for RamIndexTestEdge with fn mask_directions(self, _, _) {
  self
}

///|
impl @ds.RTreeEdgeData for RamIndexTestEdge with fn byte_width() {
  1
}

///|
impl @ds.RTreeEdgeData for RamIndexTestEdge with fn to_bytes(self) {
  Bytes::from_array([self.0])
}

///|
impl @ds.RTreeEdgeData for RamIndexTestEdge with fn from_bytes(bytes) {
  RamIndexTestEdge(bytes[0])
}

///|
test "RAM index files restore the search tree and its level offsets" {
  let leaf_path = "ram-index-test.leaves"
  let default_path = "ram-index-test.default.tar"
  let named_path = "ram-index-test.named.tar"
  let view_path = "ram-index-test.view.tar"
  defer (@sys.fileio_remove(leaf_path) catch { _ => () })
  defer (@sys.fileio_remove(default_path) catch { _ => () })
  defer (@sys.fileio_remove(named_path) catch { _ => () })
  defer (@sys.fileio_remove(view_path) catch { _ => () })
  let coordinates = @base.VectorView::new([
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1), @geo.FixedLatitude(1)),
  ])
  let tree = @ds.StaticRTree::build_file(
    [RamIndexTestEdge(42)],
    coordinates,
    leaf_path,
  )
  let leaf_data = @ds.StaticRTree::open_file(leaf_path, coordinates, bytes => {
    RamIndexTestEdge(bytes[0])
  })
  @model.write_ram_index(default_path, tree)
  let name = "/common/open_areas/rtree"
  @model.write_ram_index(named_path, tree, name~)
  let default_tree = @model.read_ram_index(default_path, leaf_data)
  let named_tree = @model.read_ram_index(named_path, leaf_data, name~)
  let tree_nodes : Array[@ds.TreeNode] = Array::make(3, {
    minimum_bounding_rectangle: @geo.RectangleInt2D::default(),
  })
  let level_starts = [99UL, 99UL, 99UL, 99UL]
  let tree_view = @base.VectorView::new(tree_nodes, offset=1)
  let level_view = @base.VectorView::new(level_starts, offset=1)
  @model.read_ram_index_into(named_path, tree_view, level_view, name~)
  assert_eq(level_starts, [99UL, 0UL, 1UL, 99UL])
  assert_eq(tree_view.size(), 1)
  let restored_view = @ds.StaticRTree::from_file_parts(
    tree_view,
    level_view,
    leaf_path,
    coordinates,
    bytes => RamIndexTestEdge(bytes[0]),
  )
  @model.write_ram_index_view(view_path, restored_view, name~)
  assert_true(
    read_test_archive_bytes(view_path) == read_test_archive_bytes(named_path),
  )
  @model.write_ram_index(view_path, named_tree, name~)
  assert_true(
    read_test_archive_bytes(view_path) == read_test_archive_bytes(named_path),
  )
  let box = @geo.RectangleInt2D::new(
    @geo.FixedLongitude(0),
    @geo.FixedLongitude(1),
    @geo.FixedLatitude(0),
    @geo.FixedLatitude(1),
  )
  assert_eq(default_tree.search_in_box(box)[0].0, 42)
  assert_eq(named_tree.search_in_box(box)[0].0, 42)
}
