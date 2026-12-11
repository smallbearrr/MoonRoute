// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/updater/updater.cpp

///|
fn update_turn_penalties(
  properties : @model.ProfileProperties,
  lookup : TurnLookupTable,
  indices : Array[@ebg.TurnIndexBlock],
  weights : Array[@base.TurnPenalty],
  durations : Array[@base.TurnPenalty],
  osm_node_ids : @model.PackedOSMIDs,
) -> Array[Int32] raise {
  if indices.length() < weights.length() ||
    durations.length() != weights.length() {
    raise @base.exception("Incompatible turn penalty and index counts")
  }
  let multiplier = properties.get_weight_multiplier()
  let updated = []
  for index, existing_weight in weights {
    let turn_index = indices[index]
    let turn = Turn::from_osm_node_ids(
      osm_node_ids[turn_index.from_id.reinterpret_as_int()],
      osm_node_ids[turn_index.via_id.reinterpret_as_int()],
      osm_node_ids[turn_index.to_id.reinterpret_as_int()],
    )
    let (weight, duration) = if lookup.get(turn) is Some(value) {
      let duration = rounded_turn_penalty(value.duration * 10.0)
      let weight = rounded_turn_penalty(
        if value.weight.is_finite() {
          value.weight * multiplier
        } else {
          duration.value().to_double() * multiplier / 10.0
        },
      )
      weights[index] = weight
      durations[index] = duration
      updated.push(index)
      (weight, duration)
    } else {
      (existing_weight, durations[index])
    }
    log_negative_turn_penalty(turn, weight, "weight")
    log_negative_turn_penalty(turn, duration, "duration")
  }
  updated
}

///|
fn rounded_turn_penalty(value : Double) -> @base.TurnPenalty raise {
  let rounded = round_away_from_zero(value)
  if !rounded.is_finite() || rounded < -32768.0 || rounded > 32767.0 {
    raise @base.exception("Turn penalty is out of range: \{value}")
  }
  @base.to_alias(Int16::from_int(rounded.to_int()))
}

///|
fn log_negative_turn_penalty(
  turn : Turn,
  penalty : @base.TurnPenalty,
  kind : String,
) -> Unit {
  let value = penalty.value()
  if value < 0 {
    updater_log(
      @base.LogWarning,
      "Negative turn \{kind} penalty at \{turn.from}, \{turn.via}, \{turn.to}: turn penalty \{value}",
    )
  }
}

///|
fn update_conditional_turns(
  weights : Array[@base.TurnPenalty],
  restrictions : Array[@model.ConditionalTurnPenalty],
  timezoner : @ds.Timezoner,
) -> Array[Int32] raise {
  let updated = []
  for restriction in restrictions {
    let point : @ds.PointT = {
      x: @geo.to_floating_longitude(restriction.location.lon).0,
      y: @geo.to_floating_latitude(restriction.location.lat).0,
    }
    if timezoner.lookup(point) is Some(local_time) &&
      @ds.check_opening_hours(restriction.conditions, civil_time(local_time)) {
      if restriction.turn_offset >= weights.length().to_uint64() {
        raise @base.exception(
          "Conditional restriction turn offset is out of range",
        )
      }
      let index = restriction.turn_offset.to_int()
      weights[index] = @base.invalid_turn_penalty
      updated.push(index)
    }
  }
  updated
}

///|
fn civil_time(time : @sys.LocalTime) -> @ds.CivilTime {
  let year = if time.month < 3 { time.year - 1 } else { time.year }
  let month_offsets : ReadOnlyArray[Int32] = [
    0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4,
  ]
  let weekday = (
      year +
      year / 4 -
      year / 100 +
      year / 400 +
      month_offsets[time.month - 1] +
      time.day
    ) %
    7
  {
    year: time.year,
    month: time.month,
    day: time.day,
    weekday,
    hour: time.hour,
    minute: time.minute,
    second: time.second,
  }
}
