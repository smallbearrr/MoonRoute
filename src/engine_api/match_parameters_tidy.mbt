// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/match_parameters_tidy.hpp

///|
pub(all) struct Thresholds {
  distance_in_meters : Double
  duration_in_seconds : Int32
}

///|
pub type Mask = Array[Bool]

///|
pub type Mapping = Array[Int32]

///|
pub(all) struct Result {
  parameters : MatchParameters
  can_be_removed : Mask
  tidied_to_original : Mapping
  was_waypoint : Mask
}

///|
fn make_tidy_result(
  params : MatchParameters,
  can_be_removed : Mask,
  tidied_to_original : Mapping,
  was_waypoint : Mask,
  clear_empty_waypoints : Bool,
) -> Result {
  let filtered = MatchParameters::new()
  for i in 0..<can_be_removed.length() {
    if !can_be_removed[i] {
      filtered.route.base.coordinates.push(params.route.base.coordinates[i])
      if was_waypoint[i] {
        filtered.route.waypoints.push(
          filtered.route.base.coordinates.length() - 1,
        )
      }
      if !params.route.base.hints.is_empty() {
        filtered.route.base.hints.push(params.route.base.hints[i])
      }
      if !params.route.base.radiuses.is_empty() {
        filtered.route.base.radiuses.push(params.route.base.radiuses[i])
      }
      if !params.route.base.bearings.is_empty() {
        filtered.route.base.bearings.push(params.route.base.bearings[i])
      }
      if !params.timestamps.is_empty() {
        filtered.timestamps.push(params.timestamps[i])
      }
    } else if was_waypoint[i] {
      let last_index = filtered.route.base.coordinates.length() - 1
      if filtered.route.waypoints.last() != Some(last_index) {
        filtered.route.waypoints.push(last_index)
      }
    }
  }
  if clear_empty_waypoints && params.route.waypoints.is_empty() {
    filtered.route.waypoints.clear()
  }
  { parameters: filtered, can_be_removed, tidied_to_original, was_waypoint, }
}

///|
pub fn keep_all(params : MatchParameters) -> Result {
  let count = params.route.base.coordinates.length()
  let can_be_removed = Array::make(count, false)
  let was_waypoint = Array::make(count, params.route.waypoints.is_empty())
  if !params.route.waypoints.is_empty() {
    for waypoint in params.route.waypoints {
      was_waypoint[waypoint] = true
    }
  }
  let tidied_to_original : Mapping = []
  for current in 0..<count {
    tidied_to_original.push(current)
  }
  make_tidy_result(
    params, can_be_removed, tidied_to_original, was_waypoint, true,
  )
}

///|
pub fn tidy(
  params : MatchParameters,
  cfg~ : Thresholds = { distance_in_meters: 15.0, duration_in_seconds: 5, },
) -> Result {
  let count = params.route.base.coordinates.length()
  let can_be_removed = Array::make(count, false)
  let was_waypoint = Array::make(count, params.route.waypoints.is_empty())
  if !params.route.waypoints.is_empty() {
    for waypoint in params.route.waypoints {
      was_waypoint[waypoint] = true
    }
  }
  let tidied_to_original : Mapping = [0]
  let uses_timestamps = !params.timestamps.is_empty()
  let mut running_distance = 0.0
  let mut running_duration : Int32 = 0
  let last_interior_bound = count - 1
  for next in 1..<last_interior_bound {
    let current = next - 1
    let distance_delta = @geo.great_circle_distance(
      params.route.base.coordinates[current],
      params.route.base.coordinates[next],
    )
    running_distance += distance_delta
    let over_distance = running_distance >= cfg.distance_in_meters
    if uses_timestamps {
      let duration_delta = params.timestamps[next].to_int() -
        params.timestamps[current].to_int()
      running_duration += duration_delta
      let over_duration = running_duration >= cfg.duration_in_seconds
      if over_distance && over_duration {
        tidied_to_original.push(next)
        running_distance = 0.0
        running_duration = 0
      } else {
        can_be_removed[next] = true
      }
    } else if over_distance {
      tidied_to_original.push(next)
      running_distance = 0.0
      running_duration = 0
    } else {
      can_be_removed[next] = true
    }
  }
  if count > 1 {
    tidied_to_original.push(count - 1)
  }
  make_tidy_result(
    params, can_be_removed, tidied_to_original, was_waypoint, false,
  )
}
