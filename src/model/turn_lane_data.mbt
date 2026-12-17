// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_lane_data.hpp, src/guidance/turn_lane_data.cpp

///|
#valtype
#derive(Eq, Debug)
pub(all) struct TurnLaneData {
  tag : Mask
  from : @base.LaneID
  to : @base.LaneID
}

///|
pub type LaneDataVector = Array[TurnLaneData]

///|
pub fn TurnLaneData::less(self : TurnLaneData, other : TurnLaneData) -> Bool {
  if self.from != other.from {
    return self.from < other.from
  }
  if self.to != other.to {
    return self.to < other.to
  }
  if self.tag == other.tag {
    return false
  }
  if self.tag == uturn {
    return self.from == 0
  }
  if other.tag == uturn {
    return other.from != 0
  }
  turn_lane_tag_order(self.tag) < turn_lane_tag_order(other.tag)
}

///|
fn turn_lane_tag_order(tag : Mask) -> Int32 {
  if tag == sharp_right {
    0
  } else if tag == right {
    1
  } else if tag == slight_right {
    2
  } else if tag == straight {
    3
  } else if tag == slight_left {
    4
  } else if tag == left {
    5
  } else if tag == sharp_left {
    6
  } else {
    7
  }
}

///|
pub fn laneDataFromDescription(
  turn_lane_description : TurnLaneDescription,
) -> LaneDataVector {
  let count = turn_lane_description.length()
  if count == 0 {
    return []
  }
  if count > 255 {
    abort("too many turn lanes")
  }
  let lane_count = count.to_byte()
  let lane_map : Map[Mask, (Byte, Byte)] = Map::new()
  let mut lane_nr = (lane_count - 1).to_int()
  for full_mask in turn_lane_description {
    for shift = 0; shift < NUM_TYPES; shift = shift + 1 {
      let mask = (1 << shift).to_uint16()
      if (mask & full_mask) == mask {
        match lane_map.get(mask) {
          Some((_, _)) => {
            let current = lane_map.get(mask).unwrap()
            lane_map.set(mask, (lane_nr.to_byte(), current.1))
          }
          None => lane_map.set(mask, (lane_nr.to_byte(), lane_nr.to_byte()))
        }
      }
    }
    lane_nr = lane_nr - 1
  }
  let lane_data : LaneDataVector = []
  for (tag, (from, to)) in lane_map {
    lane_data.push({ tag, from, to, })
  }
  lane_data.sort_by(fn(a, b) {
    if a.less(b) {
      -1
    } else if b.less(a) {
      1
    } else {
      0
    }
  })
  if !has_valid_lane_overlaps(lane_data) {
    return []
  }
  lane_data
}

///|
fn has_valid_lane_overlaps(lane_data : LaneDataVector) -> Bool {
  for index = 1; index < lane_data.length(); index = index + 1 {
    if index + 1 < lane_data.length() && (lane_data[index].tag & uturn) != empty {
      return false
    }
    if lane_data[index - 1].to > lane_data[index].from {
      return false
    }
  }
  true
}

///|
pub fn findTag(tag : Mask, data : LaneDataVector) -> Int32? {
  for index = 0; index < data.length(); index = index + 1 {
    if (tag & data[index].tag) != empty {
      return Some(index)
    }
  }
  None
}

///|
pub fn hasTag(tag : Mask, data : LaneDataVector) -> Bool {
  findTag(tag, data) is Some(_)
}
