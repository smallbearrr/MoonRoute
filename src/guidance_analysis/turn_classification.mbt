// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_classification.hpp, src/guidance/turn_classification.cpp

///|
pub fn classify_intersection(
  intersection : @model.Intersection,
  location : @geo.Coordinate,
) -> (@model.EntryClass, @model.BearingClass) {
  let intersection = intersection.copy()
  let entry_class = @model.EntryClass::EntryClass()
  let bearing_class = @model.BearingClass::new()
  if intersection.is_empty() {
    return (entry_class, bearing_class)
  }

  intersection.sort_by(fn(left, right) {
    if left.perceived_bearing < right.perceived_bearing {
      -1
    } else if left.perceived_bearing > right.perceived_bearing {
      1
    } else {
      0
    }
  })

  let last_discrete = @model.BearingClass::getDiscreteBearing(
    intersection[intersection.length() - 1].perceived_bearing.round(),
  )
  let can_be_discretized = intersection.length() <= 1 ||
    ({
      let mut previous = last_discrete
      let mut discretizable = true
      for road in intersection {
        let current = @model.BearingClass::getDiscreteBearing(
          road.perceived_bearing.round(),
        )
        if current == previous {
          discretizable = false
        }
        previous = current
      }
      discretizable
    })

  if can_be_discretized {
    let last_index = intersection.length() - 1
    if @model.BearingClass::getDiscreteBearing(
        intersection[last_index].perceived_bearing,
      ) <
      @model.BearingClass::getDiscreteBearing(intersection[0].perceived_bearing) {
      let last_road = intersection[last_index]
      ignore(intersection.remove(last_index))
      intersection.insert(0, last_road)
    }
  }

  let mut number = 0U
  let mut unrecorded = 0
  for road in intersection {
    if road.entry_allowed {
      if !can_be_discretized && !entry_class.activate(number) {
        unrecorded += 1
      } else if can_be_discretized {
        ignore(entry_class.activate(number))
      }
    }
    if can_be_discretized {
      let discrete = @model.BearingClass::getDiscreteBearing(
        road.perceived_bearing.round(),
      ).to_double()
      bearing_class.add(
        (discrete * @model.discrete_step_size).round().to_int().to_uint16(),
      )
    } else {
      bearing_class.add(road.perceived_bearing.round().to_int().to_uint16())
    }
    number += 1U
  }
  if unrecorded > 0 {
    @base.Log::new(@base.LogWarning)
    .write(
      "\{unrecorded} roads allowing entry could not be recorded at an intersection of \{number} roads (capacity \{@model.CAPACITY}) at \{@geo.to_osm_link(location)}",
    )
    .flush()
  }
  (entry_class, bearing_class)
}
