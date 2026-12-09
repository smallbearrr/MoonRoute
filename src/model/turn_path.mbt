// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/turn_path.hpp

///|
pub type TurnPathType = Byte

///|
pub const VIA_NODE_TURN_PATH : TurnPathType = 0

///|
pub const VIA_WAY_TURN_PATH : TurnPathType = 1

///|
pub const NUM_TURN_PATH_TYPES : TurnPathType = 2

///|
#derive(Eq, Compare)
pub(all) struct InputViaNodePath {
  from : @base.OSMWayID
  via : @base.OSMNodeID
  to : @base.OSMWayID
}

///|
#derive(Eq, Compare)
pub(all) struct InputViaWayPath {
  from : @base.OSMWayID
  via : Array[@base.OSMWayID]
  to : @base.OSMWayID
}

///|
#derive(Eq, Compare)
pub(all) enum InputTurnPath {
  AsNodePath(InputViaNodePath)
  AsWayPath(InputViaWayPath)
}

///|
pub fn InputTurnPath::path_type(self : InputTurnPath) -> TurnPathType {
  match self {
    AsNodePath(_) => VIA_NODE_TURN_PATH
    AsWayPath(_) => VIA_WAY_TURN_PATH
  }
}

///|
pub fn InputTurnPath::from(self : InputTurnPath) -> @base.OSMWayID {
  match self {
    AsNodePath(p) => p.from
    AsWayPath(p) => p.from
  }
}

///|
pub fn InputTurnPath::to(self : InputTurnPath) -> @base.OSMWayID {
  match self {
    AsNodePath(p) => p.to
    AsWayPath(p) => p.to
  }
}

///|
pub fn InputTurnPath::as_via_way_path(self : InputTurnPath) -> InputViaWayPath {
  match self {
    AsWayPath(p) => p
    _ => abort("turn path is not via-way")
  }
}

///|
pub fn InputTurnPath::as_via_node_path(
  self : InputTurnPath,
) -> InputViaNodePath {
  match self {
    AsNodePath(p) => p
    _ => abort("turn path is not via-node")
  }
}

///|
#derive(Eq, Compare)
pub(all) struct ViaNodePath {
  from : UInt32
  via : UInt32
  to : UInt32
}

///|
pub fn ViaNodePath::valid(self : ViaNodePath) -> Bool {
  self.from != @base.SPECIAL_NODEID &&
  self.to != @base.SPECIAL_NODEID &&
  self.via != @base.SPECIAL_NODEID
}

///|
#derive(Eq, Compare)
pub(all) struct ViaWayPath {
  from : UInt32
  via : Array[UInt32]
  to : UInt32
}

///|
pub fn ViaWayPath::valid(self : ViaWayPath) -> Bool {
  if self.from == @base.SPECIAL_NODEID ||
    self.to == @base.SPECIAL_NODEID ||
    self.via.length() < 2 {
    return false
  }
  for node in self.via {
    if node == @base.SPECIAL_NODEID {
      return false
    }
  }
  true
}

///|
#derive(Eq, Compare)
pub(all) enum TurnPath {
  NodePath(ViaNodePath)
  WayPath(ViaWayPath)
}

///|
pub fn TurnPath::to(self : TurnPath) -> UInt32 {
  match self {
    NodePath(p) => p.to
    WayPath(p) => p.to
  }
}

///|
pub fn TurnPath::from(self : TurnPath) -> UInt32 {
  match self {
    NodePath(p) => p.from
    WayPath(p) => p.from
  }
}

///|
pub fn TurnPath::first_via(self : TurnPath) -> UInt32 {
  match self {
    NodePath(p) => p.via
    WayPath(p) =>
      if p.via.length() == 0 {
        abort("empty via-way path")
      } else {
        p.via[0]
      }
  }
}

///|
pub fn TurnPath::as_via_way_path(self : TurnPath) -> ViaWayPath {
  match self {
    WayPath(p) => p
    _ => abort("turn path is not via-way")
  }
}

///|
pub fn TurnPath::as_via_node_path(self : TurnPath) -> ViaNodePath {
  match self {
    NodePath(p) => p
    _ => abort("turn path is not via-node")
  }
}

///|
pub fn TurnPath::path_type(self : TurnPath) -> TurnPathType {
  match self {
    NodePath(_) => VIA_NODE_TURN_PATH
    WayPath(_) => VIA_WAY_TURN_PATH
  }
}

///|
pub fn TurnPath::valid(self : TurnPath) -> Bool {
  match self {
    NodePath(p) => p.valid()
    WayPath(p) => p.valid()
  }
}
