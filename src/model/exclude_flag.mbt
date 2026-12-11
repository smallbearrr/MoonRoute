// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/exclude_flag.hpp

///|
pub fn exclude_flags_to_node_filter(
  number_of_nodes : @base.NodeID,
  node_data : EdgeBasedNodeDataContainer,
  properties : ProfileProperties,
) -> Array[Array[Bool]] {
  let filters = []
  for mask in properties.excludable_classes {
    if mask != INVALID_CLASS_DATA {
      filters.push(
        Array::makei(number_of_nodes.reinterpret_as_int(), node => {
          (node_data.get_class_data(node.reinterpret_as_uint()) & mask) == 0
        }),
      )
    }
  }
  filters
}
