// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/nodes_of_way.hpp

///|
pub(all) struct NodesOfWay {
  way_id : @base.OSMWayID
  node_ids : Array[@base.OSMNodeID]
}

///|
pub fn NodesOfWay::new() -> NodesOfWay {
  {
    way_id: @base.special_osm_wayid,
    node_ids: [@base.special_osm_nodeid, @base.special_osm_nodeid],
  }
}

///|
pub fn NodesOfWay::with_values(
  way_id : @base.OSMWayID,
  node_ids : Array[@base.OSMNodeID],
) -> NodesOfWay {
  { way_id, node_ids, }
}

///|
pub fn NodesOfWay::min_value() -> NodesOfWay {
  {
    way_id: @base.min_osm_wayid,
    node_ids: [@base.min_osm_nodeid, @base.min_osm_nodeid],
  }
}

///|
pub fn NodesOfWay::max_value() -> NodesOfWay {
  {
    way_id: @base.max_osm_wayid,
    node_ids: [@base.max_osm_nodeid, @base.max_osm_nodeid],
  }
}

///|
pub fn NodesOfWay::first_segment_source_id(
  self : NodesOfWay,
) -> @base.OSMNodeID {
  if self.node_ids.length() == 0 {
    abort("empty way nodes")
  }
  self.node_ids[0]
}

///|
pub fn NodesOfWay::first_segment_target_id(
  self : NodesOfWay,
) -> @base.OSMNodeID {
  if self.node_ids.length() < 2 {
    abort("way has no first segment")
  }
  self.node_ids[1]
}

///|
pub fn NodesOfWay::last_segment_source_id(self : NodesOfWay) -> @base.OSMNodeID {
  if self.node_ids.length() < 2 {
    abort("way has no last segment")
  }
  self.node_ids[self.node_ids.length() - 2]
}

///|
pub fn NodesOfWay::last_segment_target_id(self : NodesOfWay) -> @base.OSMNodeID {
  if self.node_ids.length() == 0 {
    abort("empty way nodes")
  }
  self.node_ids[self.node_ids.length() - 1]
}
