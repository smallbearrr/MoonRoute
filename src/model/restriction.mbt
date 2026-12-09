// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/restriction.hpp

///|
pub(all) struct InputTurnRestriction {
  turn_path : InputTurnPath
  is_only : Bool
  condition : Array[@ds.OpeningHours]
}

///|
pub(all) struct TurnRestriction {
  mut turn_path : TurnPath
  mut is_only : Bool
  mut condition : Array[@ds.OpeningHours]
}

///|
pub fn TurnRestriction::new(
  turn_path : TurnPath,
  is_only~ : Bool = false,
) -> TurnRestriction {
  { turn_path, is_only, condition: [], }
}

///|
pub fn TurnRestriction::default() -> TurnRestriction {
  {
    turn_path: NodePath({
      from: @base.SPECIAL_NODEID,
      via: @base.SPECIAL_NODEID,
      to: @base.SPECIAL_NODEID,
    }),
    is_only: false,
    condition: [],
  }
}

///|
pub fn TurnRestriction::is_turn_restricted(
  self : TurnRestriction,
  to : UInt32,
) -> Bool {
  if self.is_only {
    self.turn_path.to() != to
  } else {
    self.turn_path.to() == to
  }
}

///|
pub fn TurnRestriction::is_unconditional(self : TurnRestriction) -> Bool {
  self.condition.length() == 0
}

///|
pub fn TurnRestriction::valid(self : TurnRestriction) -> Bool {
  self.turn_path.valid()
}

///|
pub fn TurnRestriction::name() -> String {
  "turn restriction"
}

///|
pub fn TurnRestriction::equal_fields(
  self : TurnRestriction,
  other : TurnRestriction,
) -> Bool {
  self.is_only == other.is_only && self.turn_path == other.turn_path
}

///|
pub impl Eq for TurnRestriction with fn equal(self, other) {
  self.equal_fields(other)
}
