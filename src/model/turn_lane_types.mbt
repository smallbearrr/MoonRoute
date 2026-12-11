// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/turn_lane_types.hpp

///|
pub const NUM_TYPES : Int32 = 11

///|
pub type Mask = UInt16

///|
pub let empty : Mask = 0

///|
pub let none : Mask = 1

///|
pub let straight : Mask = 2

///|
pub let sharp_left : Mask = 4

///|
pub let left : Mask = 8

///|
pub let slight_left : Mask = 16

///|
pub let slight_right : Mask = 32

///|
pub let right : Mask = 64

///|
pub let sharp_right : Mask = 128

///|
pub let uturn : Mask = 256

///|
pub let merge_to_left : Mask = 512

///|
pub let merge_to_right : Mask = 1024

///|
pub fn laneTypeToName(type_id : Int32) -> String {
  match type_id {
    0 => "none"
    1 => "straight"
    2 => "sharp left"
    3 => "left"
    4 => "slight left"
    5 => "slight right"
    6 => "right"
    7 => "sharp right"
    8 => "uturn"
    9 => "merge to left"
    10 => "merge to right"
    _ => abort("turn lane type out of range")
  }
}

///|
pub type TurnLaneDescription = Array[Mask]

///|
pub type LaneDescriptionMap = @ds.ConcurrentIDMap[TurnLaneDescription]

///|
#derive(Eq, Debug)
pub(all) struct TurnLanesIndexedArray {
  offsets : Array[UInt32]
  masks : Array[Mask]
}

///|
pub fn transformTurnLaneMapIntoArrays(
  turn_lane_map : LaneDescriptionMap,
) -> TurnLanesIndexedArray {
  let offsets = Array::make(turn_lane_map.data.length() + 1, 0U)
  for description, id in turn_lane_map.data {
    offsets[id.reinterpret_as_int() + 1] = description
      .length()
      .reinterpret_as_uint()
  }
  for i = 1; i < offsets.length(); i = i + 1 {
    offsets[i] += offsets[i - 1]
  }
  let masks = Array::make(
    offsets[offsets.length() - 1].reinterpret_as_int(),
    empty,
  )
  for description, id in turn_lane_map.data {
    let start = offsets[id.reinterpret_as_int()].reinterpret_as_int()
    for i, mask in description {
      masks[start + i] = mask
    }
  }
  { offsets, masks, }
}
