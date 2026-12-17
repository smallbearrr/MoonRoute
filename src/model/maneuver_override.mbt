// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/maneuver_override.hpp

///|
pub(all) struct ManeuverOverride {
  node_sequence : Array[@base.NodeID]
  instruction_node : @base.NodeID
  override_type : TurnTypeEnum
  direction : DirectionModifierEnum
}

///|
#valtype
pub(all) struct StorageManeuverOverride {
  node_sequence_offset_begin : UInt32
  node_sequence_offset_end : UInt32
  start_node : @base.NodeID
  instruction_node : @base.NodeID
  override_type : TurnTypeEnum
  direction : DirectionModifierEnum
}

///|
#valtype
pub(all) struct NodeBasedTurn {
  from : @base.NodeID
  via : @base.NodeID
  to : @base.NodeID
}

///|
pub impl Eq for NodeBasedTurn with fn equal(self, other) {
  self.from == other.from && self.via == other.via && self.to == other.to
}

///|
pub impl Hash for NodeBasedTurn with fn hash_combine(self, hasher) {
  self.from.hash_combine(hasher)
  self.via.hash_combine(hasher)
  self.to.hash_combine(hasher)
}

///|
pub(all) struct UnresolvedManeuverOverride {
  mut turn_path : TurnPath
  instruction_node : @base.NodeID
  override_type : TurnTypeEnum
  direction : DirectionModifierEnum
}

///|
pub fn UnresolvedManeuverOverride::new() -> UnresolvedManeuverOverride {
  {
    turn_path: TurnPath::NodePath({
      from: @base.SPECIAL_NODEID,
      via: @base.SPECIAL_NODEID,
      to: @base.SPECIAL_NODEID,
    }),
    instruction_node: @base.SPECIAL_NODEID,
    override_type: Invalid,
    direction: MaxDirectionModifier,
  }
}

///|
pub fn UnresolvedManeuverOverride::valid(
  self : UnresolvedManeuverOverride,
) -> Bool {
  if (self.direction == MaxDirectionModifier && self.override_type == Invalid) ||
    self.instruction_node == @base.SPECIAL_NODEID ||
    !self.turn_path.valid() {
    return false
  }
  match self.turn_path {
    NodePath(path) => path.via == self.instruction_node
    WayPath(path) => path.via.contains(self.instruction_node)
  }
}

///|
pub fn UnresolvedManeuverOverride::turns(
  self : UnresolvedManeuverOverride,
) -> Array[NodeBasedTurn] {
  match self.turn_path {
    NodePath(path) => [{ from: path.from, via: path.via, to: path.to, }]
    WayPath(path) => {
      let result : Array[NodeBasedTurn] = []
      result.push({ from: path.from, via: path.via[0], to: path.via[1], })
      for i = 0; i + 2 < path.via.length(); i = i + 1 {
        result.push({
          from: path.via[i],
          via: path.via[i + 1],
          to: path.via[i + 2],
        })
      }
      let last = path.via.length() - 1
      result.push({
        from: path.via[last - 1],
        via: path.via[last],
        to: path.to,
      })
      result
    }
  }
}

///|
pub fn UnresolvedManeuverOverride::name() -> String {
  "maneuver override"
}

///|
pub(all) struct InputManeuverOverride {
  turn_path : InputTurnPath
  via_node : @base.OSMNodeID
  maneuver : String
  direction : String
}
