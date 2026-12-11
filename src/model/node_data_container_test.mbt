// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/edge_based_graph_factory.cpp

///|
test "resizing edge-based nodes initializes independent entries" {
  let container = @model.EdgeBasedNodeDataContainer::new(
    number_of_edge_based_nodes=1,
  )
  container.resize_nodes(3)
  assert_eq(container.number_of_nodes(), 3U)
  assert_false(physical_equal(container.get_node(1), container.get_node(2)))
  container.set_node_metadata(1, @base.GeometryID::new(42, true), 3, true)
  assert_eq(container.get_geometry_id(1).id, 42U)
  assert_eq(container.get_geometry_id(2).id, @base.GeometryID::default().id)
  assert_eq(container.get_node(2).annotation_id, 0U)
  assert_false(container.is_segregated(2))
}

///|
test "setting edge-based metadata preserves the component" {
  let container = @model.EdgeBasedNodeDataContainer::from_arrays(
    [
      {
        geometry_id: @base.GeometryID::default(),
        component_id: { id: 7, is_tiny: true, },
        annotation_id: 1,
        segregated: false,
      },
    ],
    [],
  )
  container.set_node_metadata(0, @base.GeometryID::new(42, true), 3, true)
  let node = container.get_node(0)
  assert_eq(node.geometry_id.id, 42U)
  assert_true(node.geometry_id.forward)
  assert_eq(node.annotation_id, 3U)
  assert_true(node.segregated)
  assert_eq(node.component_id.id, 7U)
  assert_true(node.component_id.is_tiny)
}

///|
test "shrinking edge-based nodes removes truncated entries" {
  let container = @model.EdgeBasedNodeDataContainer::new(
    number_of_edge_based_nodes=3,
  )
  container.set_node_metadata(0, @base.GeometryID::new(12, true), 1, true)
  container.set_node_metadata(2, @base.GeometryID::new(42, true), 3, true)
  container.resize_nodes(1)
  assert_eq(container.number_of_nodes(), 1U)
  container.resize_nodes(3)
  assert_eq(container.get_geometry_id(0).id, 12U)
  assert_eq(container.get_geometry_id(2).id, @base.GeometryID::default().id)
  assert_eq(container.get_node(2).annotation_id, 0U)
  assert_false(container.is_segregated(2))
}
