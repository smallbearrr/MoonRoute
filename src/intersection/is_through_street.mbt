// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/is_through_street.hpp

///|
/// Checks for an opposing road with the same name and road classification.
pub fn[Road : @model.EnableIntersectionOps] is_through_street(
  index : Int32,
  intersection : ArrayView[Road],
  node_based_graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  string_table : @model.StringTable,
  street_name_suffix_table : @model.SuffixTable,
) -> Bool {
  let selected = intersection[index].view_data()
  let selected_edge = @model.get_edge_data(node_based_graph, selected.eid)
  let selected_name = node_data_container.get_annotation(
      selected_edge.annotation_data,
    ).string_view_id
  if selected_name == @base.EMPTY_STRINGVIEWID {
    return false
  }

  // The first road represents the U-turn at the incoming position.
  for road_index in 1..<intersection.length() {
    if road_index == index {
      continue
    }
    let road = intersection[road_index].view_data()
    let edge = @model.get_edge_data(node_based_graph, road.eid)
    let name = node_data_container.get_annotation(edge.annotation_data).string_view_id
    let is_nearly_straight = @geo.angular_deviation(road.angle, selected.angle) >
      @model.STRAIGHT_ANGLE - @model.FUZZY_ANGLE_DIFFERENCE
    let have_same_name = have_identical_names(
      selected_name, name, string_table, street_name_suffix_table,
    )
    let have_same_category = selected_edge.flags.road_classification ==
      edge.flags.road_classification
    if is_nearly_straight && have_same_name && have_same_category {
      return true
    }
  }
  false
}
