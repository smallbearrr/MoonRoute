// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/contiguous_internalmem_datafacade.hpp

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_check_sum(
  self,
) {
  self.get_check_sum()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_timestamp(
  self,
) {
  self.get_timestamp()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_coordinate_of_node(
  self,
  node,
) {
  self.get_coordinate_of_node(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_osm_node_id_of_node(
  self,
  node,
) {
  self.get_osm_node_id_of_node(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_geometry_index(
  self,
  node,
) {
  self.get_geometry_index(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_component_id(
  self,
  node,
) {
  self.get_component_id(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_forward_geometry(
  self,
  id,
) {
  self.get_uncompressed_forward_geometry(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_reverse_geometry(
  self,
  id,
) {
  self.get_uncompressed_reverse_geometry(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_forward_weights(
  self,
  id,
) {
  self.get_uncompressed_forward_weights(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_reverse_weights(
  self,
  id,
) {
  self.get_uncompressed_reverse_weights(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_forward_durations(
  self,
  id,
) {
  self.get_uncompressed_forward_durations(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_reverse_durations(
  self,
  id,
) {
  self.get_uncompressed_reverse_durations(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_forward_datasources(
  self,
  id,
) {
  self.get_uncompressed_forward_datasources(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_uncompressed_reverse_datasources(
  self,
  id,
) {
  self.get_uncompressed_reverse_datasources(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_directional_segment_view(
  self,
  id,
  reverse,
) {
  self.get_directional_segment_view(id, reverse)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_weight_penalty_for_edge_id(
  self,
  edge,
) {
  self.get_weight_penalty_for_edge_id(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_duration_penalty_for_edge_id(
  self,
  edge,
) {
  self.get_duration_penalty_for_edge_id(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_datasource_name(
  self,
  id,
) {
  self.get_datasource_name(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_turn_instruction_for_edge_id(
  self,
  edge,
) {
  self.get_turn_instruction_for_edge_id(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_travel_mode(
  self,
  node,
) {
  self.get_travel_mode(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_class_data(
  self,
  node,
) {
  self.get_class_data(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn exclude_node(
  self,
  node,
) {
  self.exclude_node(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_classes(
  self,
  class_data,
) {
  self.get_classes(class_data)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_edges_in_box(
  self,
  south_west,
  north_east,
) {
  self.get_edges_in_box(south_west, north_east)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_open_areas_at(
  self,
  coordinate,
) {
  self.get_open_areas_at(coordinate)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_open_area_rings(
  self,
  area,
) {
  self.get_open_area_rings(area)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn nearest_phantom_nodes_in_range(
  self,
  coordinate,
  max_distance,
  bearing,
  approach,
  use_all_edges,
) {
  self.nearest_phantom_nodes_in_range(
    coordinate, max_distance, bearing, approach, use_all_edges,
  )
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn nearest_phantom_nodes(
  self,
  coordinate,
  max_results,
  max_distance,
  bearing,
  approach,
) {
  self.nearest_phantom_nodes(
    coordinate, max_results, max_distance, bearing, approach,
  )
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn nearest_candidates_with_alternative_from_big_component(
  self,
  coordinate,
  max_distance,
  bearing,
  approach,
  use_all_edges,
) {
  self.nearest_candidates_with_alternative_from_big_component(
    coordinate, max_distance, bearing, approach, use_all_edges,
  )
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn has_lane_data(
  self,
  edge,
) {
  self.has_lane_data(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_lane_data(
  self,
  edge,
) {
  self.get_lane_data(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_turn_description(
  self,
  lane_description_id,
) {
  self.get_turn_description(lane_description_id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_name_index(
  self,
  node,
) {
  self.get_name_index(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_name_for_id(
  self,
  id,
) {
  self.get_name_for_id(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_ref_for_id(
  self,
  id,
) {
  self.get_ref_for_id(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_pronunciation_for_id(
  self,
  id,
) {
  self.get_pronunciation_for_id(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_destinations_for_id(
  self,
  id,
) {
  self.get_destinations_for_id(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_exits_for_id(
  self,
  id,
) {
  self.get_exits_for_id(id)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_continue_straight_default(
  self,
) {
  self.get_continue_straight_default()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_map_matching_max_speed(
  self,
) {
  self.get_map_matching_max_speed()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_max_collapse_distance(
  self,
) {
  self.get_max_collapse_distance()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_weight_name(
  self,
) {
  self.get_weight_name()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_weight_precision(
  self,
) {
  self.get_weight_precision()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_weight_multiplier(
  self,
) {
  self.get_weight_multiplier()
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn pre_turn_bearing(
  self,
  edge,
) {
  self.pre_turn_bearing(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn post_turn_bearing(
  self,
  edge,
) {
  self.post_turn_bearing(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_bearing_class(
  self,
  node,
) {
  self.get_bearing_class(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_entry_class(
  self,
  edge,
) {
  self.get_entry_class(edge)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn is_left_hand_driving(
  self,
  node,
) {
  self.is_left_hand_driving(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn is_segregated(
  self,
  node,
) {
  self.is_segregated(node)
}

///|
pub impl BaseDataFacade for ContiguousInternalMemoryDataFacadeBase with fn get_overrides_that_start_at(
  self,
  node,
) {
  self.get_overrides_that_start_at(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_check_sum(self) {
  self.base.get_check_sum()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_timestamp(self) {
  self.base.get_timestamp()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_coordinate_of_node(self, node) {
  self.base.get_coordinate_of_node(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_osm_node_id_of_node(self, node) {
  self.base.get_osm_node_id_of_node(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_geometry_index(self, node) {
  self.base.get_geometry_index(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_component_id(self, node) {
  self.base.get_component_id(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_forward_geometry(self, id) {
  self.base.get_uncompressed_forward_geometry(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_reverse_geometry(self, id) {
  self.base.get_uncompressed_reverse_geometry(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_forward_weights(self, id) {
  self.base.get_uncompressed_forward_weights(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_reverse_weights(self, id) {
  self.base.get_uncompressed_reverse_weights(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_forward_durations(self, id) {
  self.base.get_uncompressed_forward_durations(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_reverse_durations(self, id) {
  self.base.get_uncompressed_reverse_durations(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_forward_datasources(self, id) {
  self.base.get_uncompressed_forward_datasources(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_uncompressed_reverse_datasources(self, id) {
  self.base.get_uncompressed_reverse_datasources(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_directional_segment_view(self, id, reverse) {
  self.base.get_directional_segment_view(id, reverse)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_weight_penalty_for_edge_id(self, edge) {
  self.base.get_weight_penalty_for_edge_id(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_duration_penalty_for_edge_id(self, edge) {
  self.base.get_duration_penalty_for_edge_id(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_datasource_name(self, id) {
  self.base.get_datasource_name(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_turn_instruction_for_edge_id(self, edge) {
  self.base.get_turn_instruction_for_edge_id(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_travel_mode(self, node) {
  self.base.get_travel_mode(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_class_data(self, node) {
  self.base.get_class_data(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn exclude_node(self, node) {
  self.base.exclude_node(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_classes(self, class_data) {
  self.base.get_classes(class_data)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_edges_in_box(self, south_west, north_east) {
  self.base.get_edges_in_box(south_west, north_east)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_open_areas_at(self, coordinate) {
  self.base.get_open_areas_at(coordinate)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_open_area_rings(self, area) {
  self.base.get_open_area_rings(area)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn nearest_phantom_nodes_in_range(
  self,
  coordinate,
  max_distance,
  bearing,
  approach,
  use_all_edges,
) {
  self.base.nearest_phantom_nodes_in_range(
    coordinate, max_distance, bearing, approach, use_all_edges,
  )
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn nearest_phantom_nodes(
  self,
  coordinate,
  max_results,
  max_distance,
  bearing,
  approach,
) {
  self.base.nearest_phantom_nodes(
    coordinate, max_results, max_distance, bearing, approach,
  )
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn nearest_candidates_with_alternative_from_big_component(
  self,
  coordinate,
  max_distance,
  bearing,
  approach,
  use_all_edges,
) {
  self.base.nearest_candidates_with_alternative_from_big_component(
    coordinate, max_distance, bearing, approach, use_all_edges,
  )
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn has_lane_data(self, edge) {
  self.base.has_lane_data(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_lane_data(self, edge) {
  self.base.get_lane_data(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_turn_description(self, lane_description_id) {
  self.base.get_turn_description(lane_description_id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_name_index(self, node) {
  self.base.get_name_index(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_name_for_id(self, id) {
  self.base.get_name_for_id(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_ref_for_id(self, id) {
  self.base.get_ref_for_id(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_pronunciation_for_id(self, id) {
  self.base.get_pronunciation_for_id(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_destinations_for_id(self, id) {
  self.base.get_destinations_for_id(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_exits_for_id(self, id) {
  self.base.get_exits_for_id(id)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_continue_straight_default(self) {
  self.base.get_continue_straight_default()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_map_matching_max_speed(self) {
  self.base.get_map_matching_max_speed()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_max_collapse_distance(self) {
  self.base.get_max_collapse_distance()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_weight_name(self) {
  self.base.get_weight_name()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_weight_precision(self) {
  self.base.get_weight_precision()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_weight_multiplier(self) {
  self.base.get_weight_multiplier()
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn pre_turn_bearing(self, edge) {
  self.base.pre_turn_bearing(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn post_turn_bearing(self, edge) {
  self.base.post_turn_bearing(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_bearing_class(self, node) {
  self.base.get_bearing_class(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_entry_class(self, edge) {
  self.base.get_entry_class(edge)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn is_left_hand_driving(self, node) {
  self.base.is_left_hand_driving(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn is_segregated(self, node) {
  self.base.is_segregated(node)
}

///|
pub impl[Algorithm] BaseDataFacade for ContiguousInternalMemoryDataFacade[
  Algorithm,
] with fn get_overrides_that_start_at(self, node) {
  self.base.get_overrides_that_start_at(node)
}
