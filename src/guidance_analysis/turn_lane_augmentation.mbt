// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_lane_augmentation.hpp, src/guidance/turn_lane_augmentation.cpp

///|
fn tag_by_modifier(modifier : @model.DirectionModifierEnum) -> @model.Mask {
  match modifier {
    @model.UTurn => @model.uturn
    @model.SharpRight => @model.sharp_right
    @model.Right => @model.right
    @model.SlightRight => @model.slight_right
    @model.Straight => @model.straight
    @model.SlightLeft => @model.slight_left
    @model.Left => @model.left
    _ => @model.sharp_left
  }
}

///|
fn count_turns(intersection : @model.Intersection) -> Int32 {
  let mut count = 0
  for road in intersection {
    if road.entry_allowed {
      count += 1
    }
  }
  count
}

///|
fn merge_none_tag(
  none_index : Int32,
  lane_data : @model.LaneDataVector,
) -> @model.LaneDataVector {
  if none_index == 0 {
    lane_data[1] = { ..lane_data[1], from: lane_data[0].from, }
    ignore(lane_data.remove(0))
  } else if none_index + 1 == lane_data.length() {
    lane_data[none_index - 1] = {
      ..lane_data[none_index - 1],
      to: lane_data[none_index].to,
    }
    ignore(lane_data.remove(none_index))
  } else if lane_data[none_index].to - lane_data[none_index].from <= 1 {
    lane_data[none_index - 1] = {
      ..lane_data[none_index - 1],
      to: lane_data[none_index].from,
    }
    lane_data[none_index + 1] = {
      ..lane_data[none_index + 1],
      from: lane_data[none_index].to,
    }
    ignore(lane_data.remove(none_index))
  }
  lane_data
}

///|
fn handle_renaming_situations(
  none_index : Int32,
  lane_data : @model.LaneDataVector,
  intersection : @model.Intersection,
) -> @model.LaneDataVector {
  let mut has_right = false
  let mut has_through = false
  let mut has_left = false
  for road in intersection {
    if road.entry_allowed {
      let modifier = road.instruction.direction_modifier_value()
      has_right = has_right ||
        modifier == @model.Right ||
        modifier == @model.SlightRight ||
        modifier == @model.SharpRight
      has_through = has_through || modifier == @model.Straight
      has_left = has_left ||
        modifier == @model.Left ||
        modifier == @model.SlightLeft ||
        modifier == @model.SharpLeft
    }
  }
  if none_index == 0 {
    if has_right &&
      (
        lane_data.length() == 1 ||
        (
          lane_data[1].tag != @model.sharp_right &&
          lane_data[1].tag != @model.right
        )
      ) {
      lane_data[0] = { ..lane_data[0], tag: @model.right, }
      if lane_data.length() > 1 && lane_data[1].tag == @model.straight {
        lane_data[1] = { ..lane_data[1], from: lane_data[0].from, }
        lane_data[0] = { ..lane_data[0], to: lane_data[0].from, }
      }
    } else if has_through &&
      (lane_data.length() == 1 || lane_data[1].tag != @model.straight) {
      lane_data[0] = { ..lane_data[0], tag: @model.straight, }
    }
  } else if none_index + 1 == lane_data.length() {
    let previous = lane_data[none_index - 1].tag
    if has_left && previous != @model.sharp_left && previous != @model.left {
      lane_data[none_index] = { ..lane_data[none_index], tag: @model.left, }
      if previous == @model.straight {
        lane_data[none_index - 1] = {
          ..lane_data[none_index - 1],
          to: lane_data[none_index].to,
        }
        lane_data[none_index] = {
          ..lane_data[none_index],
          from: lane_data[none_index].to,
        }
      }
    } else if has_through && previous != @model.straight {
      lane_data[none_index] = { ..lane_data[none_index], tag: @model.straight, }
    }
  } else {
    let next_tag = lane_data[none_index + 1].tag
    let previous_tag = lane_data[none_index - 1].tag
    if (
        next_tag == @model.left ||
        next_tag == @model.slight_left ||
        next_tag == @model.sharp_left
      ) &&
      (
        previous_tag == @model.right ||
        previous_tag == @model.slight_right ||
        previous_tag == @model.sharp_right
      ) {
      lane_data[none_index] = { ..lane_data[none_index], tag: @model.straight, }
    }
  }
  lane_data
}

///|
fn augment_multiple(
  none_index : Int32,
  connection_count : Int32,
  lane_data : @model.LaneDataVector,
  intersection : @model.Intersection,
) -> @model.LaneDataVector {
  let required = connection_count - lane_data.length()
  let range = if none_index == 0 {
    let mut count = 0
    let mut end = 0
    for index = 1; index < intersection.length(); index = index + 1 {
      if intersection[index].entry_allowed {
        count += 1
      }
      if count > required {
        end = index + 1
        break
      }
    }
    (1, end)
  } else if none_index + 1 == lane_data.length() {
    let mut count = 0
    let mut begin = 0
    for index = intersection.length() - 1; index > 0; index = index - 1 {
      if intersection[index].entry_allowed {
        count += 1
      }
      if count > required {
        begin = index
        break
      }
    }
    (begin, intersection.length())
  } else {
    let mut count = 0
    let mut begin = 1
    for index = 1; index < intersection.length(); index = index + 1 {
      if intersection[index].entry_allowed {
        count += 1
      }
      if count >= none_index {
        begin = index + 1
        break
      }
    }
    count = 0
    let mut end = 0
    for index = begin; index < intersection.length(); index = index + 1 {
      if intersection[index].entry_allowed {
        count += 1
      }
      if count > required {
        end = index + 1
        break
      }
    }
    (begin, end)
  }
  let (begin, end) = range
  let mut allowed = 0
  for index = begin; index < end; index = index + 1 {
    if intersection[index].entry_allowed {
      allowed += 1
    }
  }
  if allowed > 1 && lane_data[none_index].to - lane_data[none_index].from >= 1 {
    let mut straight_index = end
    for index = begin; index < end; index = index + 1 {
      if intersection[index].instruction.direction_modifier_value() ==
        @model.Straight {
        straight_index = index
        break
      }
    }
    if straight_index != end {
      for index = begin; index < straight_index; index = index + 1 {
        lane_data.push({
          tag: tag_by_modifier(
            intersection[index].instruction.direction_modifier_value(),
          ),
          from: lane_data[none_index].from,
          to: lane_data[none_index].from,
        })
      }
      lane_data.push({
        tag: tag_by_modifier(
          intersection[straight_index].instruction.direction_modifier_value(),
        ),
        from: lane_data[none_index].from,
        to: lane_data[none_index].to,
      })
      for index = straight_index + 1; index < end; index = index + 1 {
        lane_data.push({
          tag: tag_by_modifier(
            intersection[index].instruction.direction_modifier_value(),
          ),
          from: lane_data[none_index].to,
          to: lane_data[none_index].to,
        })
      }
      ignore(lane_data.remove(none_index))
    }
    lane_data
  } else {
    for index = begin; index < end; index = index + 1 {
      if intersection[index].entry_allowed {
        lane_data.push({
          tag: tag_by_modifier(
            intersection[index].instruction.direction_modifier_value(),
          ),
          from: lane_data[none_index].from,
          to: lane_data[none_index].to,
        })
      }
    }
    ignore(lane_data.remove(none_index))
    lane_data
  }
}

///|
pub fn handle_none_value_at_simple_turn(
  lane_data : @model.LaneDataVector,
  intersection : @model.Intersection,
) -> @model.LaneDataVector {
  let lane_data = lane_data.copy()
  if intersection.is_empty() ||
    lane_data.is_empty() ||
    !@model.hasTag(@model.none, lane_data) {
    return lane_data
  }
  let connection_count = count_turns(intersection) -
    (if intersection[0].entry_allowed &&
      lane_data[lane_data.length() - 1].tag != @model.uturn {
      1
    } else {
      0
    })
  let none_index = @model.findTag(@model.none, lane_data).unwrap()
  if connection_count > lane_data.length() {
    ignore(
      augment_multiple(none_index, connection_count, lane_data, intersection),
    )
  } else if connection_count < lane_data.length() {
    if connection_count + 1 == lane_data.length() {
      ignore(merge_none_tag(none_index, lane_data))
    } else {
      return lane_data
    }
  } else {
    ignore(handle_renaming_situations(none_index, lane_data, intersection))
  }
  lane_data.sort_by(fn(left, right) {
    if left.less(right) {
      -1
    } else if right.less(left) {
      1
    } else {
      0
    }
  })
  lane_data
}
