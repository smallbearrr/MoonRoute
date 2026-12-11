// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/turn_path_compressor.hpp, src/extractor/turn_path_compressor.cpp

///|
priv enum TurnPathLocation {
  Restriction(@model.TurnRestriction)
  ManeuverOverride(@model.UnresolvedManeuverOverride)
}

///|
pub struct TurnPathCompressor {
  priv starts : Map[@base.NodeID, Array[TurnPathLocation]]
  priv vias : Map[@base.NodeID, Array[TurnPathLocation]]
  priv ends : Map[@base.NodeID, Array[TurnPathLocation]]
}

///|
fn index_turn_path(
  index : Map[@base.NodeID, Array[TurnPathLocation]],
  node : @base.NodeID,
  location : TurnPathLocation,
) -> Unit {
  match index.get(node) {
    Some(locations) => locations.push(location)
    None => index[node] = [location]
  }
}

///|
/// Indexes the restrictions and maneuver overrides for in-place path updates.
pub fn TurnPathCompressor::TurnPathCompressor(
  restrictions : Array[@model.TurnRestriction],
  maneuver_overrides : Array[@model.UnresolvedManeuverOverride],
) -> TurnPathCompressor {
  let self = { starts: {}, vias: {}, ends: {}, }
  fn add_path(path : @model.TurnPath, location : TurnPathLocation) {
    index_turn_path(self.starts, path.from(), location)
    index_turn_path(self.ends, path.to(), location)
    if path is WayPath(way) {
      for node in way.via {
        index_turn_path(self.vias, node, location)
      }
    }
  }

  for restriction in restrictions {
    add_path(restriction.turn_path, Restriction(restriction))
  }
  for maneuver in maneuver_overrides {
    add_path(maneuver.turn_path, ManeuverOverride(maneuver))
  }
  self
}

///|
fn TurnPathLocation::path(self : TurnPathLocation) -> @model.TurnPath {
  match self {
    Restriction(restriction) => restriction.turn_path
    ManeuverOverride(maneuver) => maneuver.turn_path
  }
}

///|
fn TurnPathLocation::set_path(
  self : TurnPathLocation,
  path : @model.TurnPath,
) -> Unit {
  match self {
    Restriction(restriction) => restriction.turn_path = path
    ManeuverOverride(maneuver) => maneuver.turn_path = path
  }
}

///|
/// Updates the indexed paths after contracting `from`–`via`–`to` to `from`–`to`.
/// The caller chooses contractible nodes, preserving restriction entry and exit
/// nodes and maneuver instruction nodes.
pub fn TurnPathCompressor::compress(
  self : TurnPathCompressor,
  from : @base.NodeID,
  via : @base.NodeID,
  to : @base.NodeID,
) -> Unit {
  if self.starts.get(via) is Some(locations) {
    self.starts.remove(via)
    for location in locations {
      let path = location.path()
      // The indexed start is via, and the next node is one of its neighbors.
      let start = if path.first_via() == to { from } else { to }
      let updated = match path {
        NodePath(p) => @model.TurnPath::NodePath({ ..p, from: start, })
        WayPath(p) => @model.TurnPath::WayPath({ ..p, from: start, })
      }
      location.set_path(updated)
      index_turn_path(self.starts, start, location)
    }
  }
  if self.ends.get(via) is Some(locations) {
    self.ends.remove(via)
    for location in locations {
      let path = location.path()
      // The indexed end is via, and the preceding node is one of its neighbors.
      let last_via = match path {
        NodePath(p) => p.via
        WayPath(p) => p.via[p.via.length() - 1]
      }
      let end = if last_via == from { to } else { from }
      let updated = match path {
        NodePath(p) => @model.TurnPath::NodePath({ ..p, to: end, })
        WayPath(p) => @model.TurnPath::WayPath({ ..p, to: end, })
      }
      location.set_path(updated)
      index_turn_path(self.ends, end, location)
    }
  }
  if self.vias.get(via) is Some(locations) {
    for location in locations {
      let path = location.path().as_via_way_path()
      let nodes = path.via.filter(node => node != via)
      location.set_path(@model.TurnPath::WayPath({ ..path, via: nodes, }))
    }
    self.vias.remove(via)
  }
}
