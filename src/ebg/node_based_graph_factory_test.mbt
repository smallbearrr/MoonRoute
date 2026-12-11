// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/node_based_graph_factory.hpp, src/extractor/node_based_graph_factory.cpp

///|
test "releasing node IDs empties the previously returned container" {
  let environment : CompressorTestEnvironment = {
    properties: @model.ProfileProperties::new(),
    turn_callback: _ => (),
    scripting_state: @profile_api.ScriptingEnvironmentState::new(),
  }
  let node_ids = @model.PackedOSMIDs::new()
  node_ids.push_back(@base.to_alias(101UL))
  node_ids.push_back(@base.to_alias(102UL))
  let coordinates = [
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1), @geo.FixedLatitude(0)),
  ]
  let flags : @model.NodeBasedEdgeClassification = {
    ..@model.NodeBasedEdgeClassification::new(),
    forward: true,
    backward: true,
  }
  let edges : Array[@model.NodeBasedEdge] = [
    {
      ..@model.NodeBasedEdge::new(),
      source: 0,
      target: 1,
      weight: @base.to_alias(1),
      duration: @base.to_alias(1),
      distance: @base.to_alias(1.0),
      annotation_data: 0,
      flags,
    },
  ]
  let factory = @ebg.NodeBasedGraphFactory::new(
    environment,
    [],
    [],
    coordinates,
    node_ids,
    edges[:],
    [default_annotation()],
  )
  let previously_returned = factory.get_osm_nodes()
  let replacement = @model.PackedOSMIDs::new()
  replacement.push_back(@base.to_alias(201UL))
  replacement.push_back(@base.to_alias(202UL))
  node_ids.swap(replacement)

  assert_eq(previously_returned.size(), 2)
  assert_eq(previously_returned[0].value(), 101UL)
  assert_eq(previously_returned[1].value(), 102UL)
  assert_eq(replacement.size(), 0)

  factory.release_osm_nodes()

  assert_eq(previously_returned.size(), 0)
  assert_true(physical_equal(previously_returned, factory.get_osm_nodes()))
  assert_eq(node_ids.size(), 2)
  assert_eq(node_ids[0].value(), 201UL)
  assert_eq(node_ids[1].value(), 202UL)
}
