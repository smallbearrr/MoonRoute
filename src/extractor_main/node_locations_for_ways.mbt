// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/node_locations_for_ways.hpp, src/extractor/node_locations_for_ways.cpp

///|
pub(all) struct WayNodeRef {
  node_id : @base.OSMNodeID
  mut location : @geo.FloatCoordinate?
}

///|
pub fn WayNodeRef::new(node_id : @base.OSMNodeID) -> WayNodeRef {
  { node_id, location: None, }
}

///|
pub(all) struct Way {
  mut nodes : Array[WayNodeRef]
}

///|
pub fn Way::new(nodes : Array[WayNodeRef]) -> Way {
  { nodes, }
}

///|
pub struct NodeLocationsForWays {
  priv all_nodes_list : Array[@model.QueryNode]
  priv mut error : Bool
}

///|
pub fn NodeLocationsForWays::new(
  all_nodes_list : Array[@model.QueryNode],
) -> NodeLocationsForWays {
  { all_nodes_list, error: false, }
}

///|
pub fn NodeLocationsForWays::error(self : NodeLocationsForWays) -> Bool {
  self.error
}

///|
pub fn NodeLocationsForWays::set_error(
  self : NodeLocationsForWays,
  error : Bool,
) -> Unit {
  self.error = error
}

///|
pub fn NodeLocationsForWays::prepare_for_lookup(
  self : NodeLocationsForWays,
) -> Unit {
  self.all_nodes_list.sort_by(fn(left, right) {
    Compare::compare(left.node_id, right.node_id)
  })
}

///|
fn NodeLocationsForWays::get_node_location(
  self : NodeLocationsForWays,
  node_id : @base.OSMNodeID,
) -> @geo.FloatCoordinate? {
  let mut low = 0
  let mut high = self.all_nodes_list.length()
  while low < high {
    let middle = low + (high - low) / 2
    if self.all_nodes_list[middle].node_id < node_id {
      low = middle + 1
    } else {
      high = middle
    }
  }
  if low < self.all_nodes_list.length() &&
    self.all_nodes_list[low].node_id == node_id {
    Some(
      @geo.FloatCoordinate::from_fixed(
        self.all_nodes_list[low].lon,
        self.all_nodes_list[low].lat,
      ),
    )
  } else {
    None
  }
}

///|
pub fn NodeLocationsForWays::way(
  self : NodeLocationsForWays,
  way : Way,
) -> Unit {
  for node_ref in way.nodes {
    node_ref.location = self.get_node_location(node_ref.node_id)
    if node_ref.location is None {
      self.error = true
    }
  }
}
