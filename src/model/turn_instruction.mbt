// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_instruction.hpp

///|
pub type DirectionModifierEnum = Byte

///|
pub const UTurn : DirectionModifierEnum = 0

///|
pub const SharpRight : DirectionModifierEnum = 1

///|
pub const Right : DirectionModifierEnum = 2

///|
pub const SlightRight : DirectionModifierEnum = 3

///|
pub const Straight : DirectionModifierEnum = 4

///|
pub const SlightLeft : DirectionModifierEnum = 5

///|
pub const Left : DirectionModifierEnum = 6

///|
pub const SharpLeft : DirectionModifierEnum = 7

///|
pub const MaxDirectionModifier : DirectionModifierEnum = 8

///|
pub type TurnTypeEnum = Byte

///|
pub const Invalid : TurnTypeEnum = 0

///|
pub const NewName : TurnTypeEnum = 1

///|
pub const Continue : TurnTypeEnum = 2

///|
pub const Turn : TurnTypeEnum = 3

///|
pub const Merge : TurnTypeEnum = 4

///|
pub const OnRamp : TurnTypeEnum = 5

///|
pub const OffRamp : TurnTypeEnum = 6

///|
pub const Fork : TurnTypeEnum = 7

///|
pub const EndOfRoad : TurnTypeEnum = 8

///|
pub const Notification : TurnTypeEnum = 9

///|
pub const EnterRoundabout : TurnTypeEnum = 10

///|
pub const EnterAndExitRoundabout : TurnTypeEnum = 11

///|
pub const EnterRotary : TurnTypeEnum = 12

///|
pub const EnterAndExitRotary : TurnTypeEnum = 13

///|
pub const EnterRoundaboutIntersection : TurnTypeEnum = 14

///|
pub const EnterAndExitRoundaboutIntersection : TurnTypeEnum = 15

///|
pub const NoTurn : TurnTypeEnum = 17

///|
pub const Suppressed : TurnTypeEnum = 18

///|
pub const EnterRoundaboutAtExit : TurnTypeEnum = 19

///|
pub const ExitRoundabout : TurnTypeEnum = 20

///|
pub const EnterRotaryAtExit : TurnTypeEnum = 21

///|
pub const ExitRotary : TurnTypeEnum = 22

///|
pub const EnterRoundaboutIntersectionAtExit : TurnTypeEnum = 23

///|
pub const ExitRoundaboutIntersection : TurnTypeEnum = 24

///|
pub const StayOnRoundabout : TurnTypeEnum = 25

///|
pub const Sliproad : TurnTypeEnum = 26

///|
pub const MaxTurnType : TurnTypeEnum = 27

///|
#valtype
#derive(Eq, Debug)
pub(all) struct TurnInstruction {
  type_ : TurnTypeEnum
  direction_modifier : DirectionModifierEnum
}

///|
pub fn TurnInstruction::new(
  type_ : TurnTypeEnum,
  direction_modifier : DirectionModifierEnum,
) -> TurnInstruction {
  { type_, direction_modifier, }
}

///|
pub fn TurnInstruction::invalid() -> TurnInstruction {
  { type_: Invalid, direction_modifier: UTurn, }
}

///|
pub fn TurnInstruction::no_turn() -> TurnInstruction {
  { type_: NoTurn, direction_modifier: UTurn, }
}

///|
pub fn TurnInstruction::suppressed(
  modifier : DirectionModifierEnum,
) -> TurnInstruction {
  { type_: Suppressed, direction_modifier: modifier, }
}

///|
pub fn TurnInstruction::remain_roundabout(
  _kind : RoundaboutType,
  modifier : DirectionModifierEnum,
) -> TurnInstruction {
  { type_: StayOnRoundabout, direction_modifier: modifier, }
}

///|
pub fn TurnInstruction::enter_roundabout(
  roundabout_type : RoundaboutType,
  modifier : DirectionModifierEnum,
) -> TurnInstruction {
  let type_ = match roundabout_type {
    None => Invalid
    Roundabout => EnterRoundabout
    Rotary => EnterRotary
    RoundaboutIntersection => EnterRoundaboutIntersection
  }
  { type_, direction_modifier: modifier, }
}

///|
pub fn TurnInstruction::exit_roundabout(
  roundabout_type : RoundaboutType,
  modifier : DirectionModifierEnum,
) -> TurnInstruction {
  let type_ = match roundabout_type {
    None => Invalid
    Roundabout => ExitRoundabout
    Rotary => ExitRotary
    RoundaboutIntersection => ExitRoundaboutIntersection
  }
  { type_, direction_modifier: modifier, }
}

///|
pub fn TurnInstruction::enter_and_exit_roundabout(
  roundabout_type : RoundaboutType,
  modifier : DirectionModifierEnum,
) -> TurnInstruction {
  let type_ = match roundabout_type {
    None => Invalid
    Roundabout => EnterAndExitRoundabout
    Rotary => EnterAndExitRotary
    RoundaboutIntersection => EnterAndExitRoundaboutIntersection
  }
  { type_, direction_modifier: modifier, }
}

///|
pub fn TurnInstruction::enter_roundabout_at_exit(
  roundabout_type : RoundaboutType,
  modifier : DirectionModifierEnum,
) -> TurnInstruction {
  let type_ = match roundabout_type {
    None => Invalid
    Roundabout => EnterRoundaboutAtExit
    Rotary => EnterRotaryAtExit
    RoundaboutIntersection => EnterRoundaboutIntersectionAtExit
  }
  { type_, direction_modifier: modifier, }
}

///|
pub fn TurnInstruction::is_uturn(self : TurnInstruction) -> Bool {
  self.type_ != NoTurn && self.direction_modifier == UTurn
}

///|
pub fn TurnInstruction::turn_type(self : TurnInstruction) -> TurnTypeEnum {
  self.type_
}

///|
pub fn TurnInstruction::direction_modifier_value(
  self : TurnInstruction,
) -> DirectionModifierEnum {
  self.direction_modifier
}

///|
pub fn hasRoundaboutType(i : TurnInstruction) -> Bool {
  match i.type_ {
    EnterRoundabout
    | EnterAndExitRoundabout
    | EnterRotary
    | EnterAndExitRotary
    | EnterRoundaboutIntersection
    | EnterAndExitRoundaboutIntersection
    | EnterRoundaboutAtExit
    | ExitRoundabout
    | EnterRotaryAtExit
    | ExitRotary
    | EnterRoundaboutIntersectionAtExit
    | ExitRoundaboutIntersection
    | StayOnRoundabout => true
    _ => false
  }
}

///|
pub fn entersRoundabout(i : TurnInstruction) -> Bool {
  match i.type_ {
    EnterRoundabout
    | EnterRotary
    | EnterRoundaboutIntersection
    | EnterRoundaboutAtExit
    | EnterRotaryAtExit
    | EnterRoundaboutIntersectionAtExit
    | EnterAndExitRoundabout
    | EnterAndExitRotary
    | EnterAndExitRoundaboutIntersection => true
    _ => false
  }
}

///|
pub fn leavesRoundabout(i : TurnInstruction) -> Bool {
  match i.type_ {
    ExitRoundabout
    | ExitRotary
    | ExitRoundaboutIntersection
    | EnterAndExitRoundabout
    | EnterAndExitRotary
    | EnterAndExitRoundaboutIntersection => true
    _ => false
  }
}

///|
pub fn staysOnRoundabout(i : TurnInstruction) -> Bool {
  match i.type_ {
    StayOnRoundabout
    | EnterRoundaboutAtExit
    | EnterRotaryAtExit
    | EnterRoundaboutIntersectionAtExit => true
    _ => false
  }
}

///|
pub fn isSilent(i : TurnInstruction) -> Bool {
  i.type_ == NoTurn || i.type_ == Suppressed || i.type_ == StayOnRoundabout
}

///|
pub fn hasRampType(i : TurnInstruction) -> Bool {
  i.type_ == OffRamp || i.type_ == OnRamp
}

///|
pub fn getTurnDirection(angle : Double) -> DirectionModifierEnum {
  if angle > 0.0 && angle < 60.0 {
    SharpRight
  } else if angle >= 60.0 && angle < 140.0 {
    Right
  } else if angle >= 140.0 && angle < 160.0 {
    SlightRight
  } else if angle >= 160.0 && angle <= 200.0 {
    Straight
  } else if angle > 200.0 && angle <= 220.0 {
    SlightLeft
  } else if angle > 220.0 && angle <= 300.0 {
    Left
  } else if angle > 300.0 && angle < 360.0 {
    SharpLeft
  } else {
    UTurn
  }
}

///|
pub fn mirrorDirectionModifier(
  modifier : DirectionModifierEnum,
) -> DirectionModifierEnum {
  match modifier {
    UTurn => UTurn
    SharpRight => SharpLeft
    Right => Left
    SlightRight => SlightLeft
    Straight => Straight
    SlightLeft => SlightRight
    Left => Right
    SharpLeft => SharpRight
    _ => abort("invalid direction modifier")
  }
}

///|
pub fn hasLeftModifier(i : TurnInstruction) -> Bool {
  i.direction_modifier == SharpLeft ||
  i.direction_modifier == Left ||
  i.direction_modifier == SlightLeft
}

///|
pub fn hasRightModifier(i : TurnInstruction) -> Bool {
  i.direction_modifier == SharpRight ||
  i.direction_modifier == Right ||
  i.direction_modifier == SlightRight
}

///|
pub fn isLeftTurn(i : TurnInstruction) -> Bool {
  if i.type_ == Merge {
    hasRightModifier(i)
  } else {
    hasLeftModifier(i)
  }
}

///|
pub fn isRightTurn(i : TurnInstruction) -> Bool {
  if i.type_ == Merge {
    hasLeftModifier(i)
  } else {
    hasRightModifier(i)
  }
}

///|
pub fn bearingToDirectionModifier(bearing : Double) -> DirectionModifierEnum {
  if bearing < 135.0 {
    Right
  } else if bearing <= 225.0 {
    Straight
  } else {
    Left
  }
}

///|
pub fn instructionTypeToString(type_ : TurnTypeEnum) -> String {
  match type_ {
    Invalid | NoTurn | Suppressed | StayOnRoundabout | Sliproad => "invalid"
    NewName => "new name"
    Continue => "continue"
    Turn => "turn"
    Merge => "merge"
    OnRamp => "on ramp"
    OffRamp => "off ramp"
    Fork => "fork"
    EndOfRoad => "end of road"
    Notification => "notification"
    EnterRoundabout | EnterRoundaboutAtExit => "roundabout"
    EnterAndExitRoundabout | ExitRoundabout => "exit roundabout"
    EnterRotary | EnterRotaryAtExit => "rotary"
    EnterAndExitRotary | ExitRotary => "exit rotary"
    EnterRoundaboutIntersection | EnterRoundaboutIntersectionAtExit =>
      "roundabout turn"
    EnterAndExitRoundaboutIntersection => "roundabout turn"
    ExitRoundaboutIntersection => "exit roundabout turn"
    16 => "use lane"
    MaxTurnType => "MAXVALUE"
    _ => "MAXVALUE"
  }
}

///|
pub fn internalInstructionTypeToString(type_ : TurnTypeEnum) -> String {
  match type_ {
    Invalid => "(not set)"
    NoTurn => "(noturn)"
    Suppressed => "(suppressed)"
    StayOnRoundabout => "(stay on roundabout)"
    Sliproad => "(sliproad)"
    NewName => "new name"
    Continue => "continue"
    Turn => "turn"
    Merge => "merge"
    OnRamp => "on ramp"
    OffRamp => "off ramp"
    Fork => "fork"
    EndOfRoad => "end of road"
    Notification => "notification"
    EnterRoundabout => "enter roundabout"
    EnterAndExitRoundabout => "enter and exit roundabout"
    EnterRotary => "enter rotary"
    EnterAndExitRotary => "enter and exit rotary"
    EnterRoundaboutIntersection => "enter roundabout turn"
    EnterAndExitRoundaboutIntersection => "enter and exit roundabout turn"
    16 => "use lane"
    EnterRoundaboutAtExit | StayOnRoundabout => "roundabout"
    ExitRoundabout => "exit roundabout"
    EnterRotaryAtExit => "rotary"
    ExitRotary => "exit rotary"
    EnterRoundaboutIntersectionAtExit => "roundabout turn"
    ExitRoundaboutIntersection => "exit roundabout turn"
    _ => "MAXVALUE"
  }
}

///|
pub fn instructionModifierToString(modifier : DirectionModifierEnum) -> String {
  match modifier {
    UTurn => "uturn"
    SharpRight => "sharp right"
    Right => "right"
    SlightRight => "slight right"
    Straight => "straight"
    SlightLeft => "slight left"
    Left => "left"
    SharpLeft => "sharp left"
    _ => "UNDEFINED"
  }
}
