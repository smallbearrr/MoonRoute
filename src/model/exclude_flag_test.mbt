// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/exclude_flag.hpp

///|
test "exclude filters skip invalid masks and reject matching classes" {
  let annotations : Array[@model.NodeBasedEdgeAnnotation] = [
    {
      string_view_id: 0,
      lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
      classes: 1,
      travel_mode: @model.TRAVEL_MODE_DRIVING,
      is_left_hand_driving: false,
    },
    {
      string_view_id: 0,
      lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
      classes: 3,
      travel_mode: @model.TRAVEL_MODE_CYCLING,
      is_left_hand_driving: true,
    },
    {
      string_view_id: 0,
      lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
      classes: 0,
      travel_mode: @model.TRAVEL_MODE_WALKING,
      is_left_hand_driving: false,
    },
  ]
  let nodes : Array[@model.EdgeBasedNode] = [
    {
      geometry_id: @base.GeometryID::new(0, false),
      component_id: { id: 0, is_tiny: false, },
      annotation_id: 0,
      segregated: false,
    },
    {
      geometry_id: @base.GeometryID::new(0, false),
      component_id: { id: 0, is_tiny: false, },
      annotation_id: 1,
      segregated: false,
    },
    {
      geometry_id: @base.GeometryID::new(0, false),
      component_id: { id: 0, is_tiny: false, },
      annotation_id: 2,
      segregated: false,
    },
  ]
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays(
    nodes, annotations,
  )
  let properties = @model.ProfileProperties::new()
  properties.excludable_classes = [1, 255, 2]
  let filters = @model.exclude_flags_to_node_filter(3, node_data, properties)
  assert_eq(filters.length(), 2)
  assert_eq(filters[0], [false, false, true])
  assert_eq(filters[1], [true, false, true])
}
