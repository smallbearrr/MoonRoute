// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/node_locations_for_ways.hpp, src/extractor/node_locations_for_ways.cpp

///|
test "extractor/node_locations_for_ways/sorts_and_fills_locations_while_latching_missing_nodes" {
  let first : @base.OSMNodeID = @base.to_alias(1UL)
  let missing : @base.OSMNodeID = @base.to_alias(2UL)
  let last : @base.OSMNodeID = @base.to_alias(3UL)
  let nodes = [
    @model.QueryNode::new(
      @geo.FixedLongitude(12_000_000),
      @geo.FixedLatitude(-34_000_000),
      last,
    ),
    @model.QueryNode::new(
      @geo.FixedLongitude(-56_000_000),
      @geo.FixedLatitude(78_000_000),
      first,
    ),
  ]
  let handler = NodeLocationsForWays::new(nodes)
  handler.prepare_for_lookup()
  assert_eq(nodes[0].node_id.value(), 1UL)
  assert_eq(nodes[1].node_id.value(), 3UL)
  assert_false(handler.error())

  let old_location = @geo.FloatCoordinate::new(
    @geo.FloatLongitude(0.0),
    @geo.FloatLatitude(0.0),
  )
  let missing_ref = WayNodeRef::{
    node_id: missing,
    location: Some(old_location),
  }
  let first_ref = WayNodeRef::new(first)
  let last_ref = WayNodeRef::new(last)
  handler.way(Way::new([last_ref, missing_ref, first_ref]))
  assert_eq(
    last_ref.location,
    Some(
      @geo.FloatCoordinate::new(
        @geo.FloatLongitude(12.0),
        @geo.FloatLatitude(-34.0),
      ),
    ),
  )
  assert_eq(missing_ref.location, None)
  assert_eq(
    first_ref.location,
    Some(
      @geo.FloatCoordinate::new(
        @geo.FloatLongitude(-56.0),
        @geo.FloatLatitude(78.0),
      ),
    ),
  )
  assert_true(handler.error())

  handler.way(Way::new([first_ref]))
  assert_true(handler.error())
  handler.set_error(false)
  assert_false(handler.error())
}
