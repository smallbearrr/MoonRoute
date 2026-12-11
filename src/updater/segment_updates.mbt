// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/updater/updater.cpp

///|
fn convert_segment_duration(
  speed : Double,
  distance : Double,
) -> @base.SegmentDuration raise {
  if speed <= 0.0 {
    return @base.invalid_segment_duration
  }
  let duration = distance / (speed / 3.6)
  @base.to_alias(
    rounded_segment_value(
      duration * 10.0,
      @base.max_segment_duration.value(),
      "duration",
    ),
  )
}

///|
fn convert_segment_weight(
  rate : Double,
  distance : Double,
  multiplier : Double,
) -> @base.SegmentWeight raise {
  if rate <= 0.0 {
    return @base.invalid_segment_weight
  }
  let weight = distance / rate
  @base.to_alias(
    rounded_segment_value(
      weight * multiplier,
      @base.max_segment_weight.value(),
      "weight",
    ),
  )
}

///|
fn rounded_segment_value(
  value : Double,
  maximum : UInt32,
  kind : String,
) -> UInt32 raise {
  let rounded = round_away_from_zero(value)
  if !rounded.is_finite() || rounded < 0.0 || rounded > 4294967295.0 {
    raise @base.exception("Segment \{kind} is out of range: \{value}")
  }
  let result = rounded.to_uint().max(1U)
  if result > maximum {
    updater_log(
      @base.LogWarning,
      "Clamping segment \{kind} \{result} to \{maximum}",
    )
    maximum
  } else {
    result
  }
}

///|
priv struct SegmentUpdates {
  config : UpdaterConfig
  properties : @model.ProfileProperties
  speeds : SegmentLookupTable
  osm_node_ids : @model.PackedOSMIDs
  multiplier : Double
  source_counts : Array[Int32]
  warn_duration_update : (String) -> Unit
  mut fallbacks : UInt32
}

///|
fn update_segment_data(
  config : UpdaterConfig,
  properties : @model.ProfileProperties,
  speeds : SegmentLookupTable,
  data : @model.SegmentDataContainer,
  coordinates : Array[@geo.Coordinate],
  osm_node_ids : @model.PackedOSMIDs,
  warn_duration_update~ : (String) -> Unit = message => {
    updater_log(@base.LogWarning, message)
  },
) -> Array[@base.GeometryID] raise {
  let updates = SegmentUpdates::{
    config,
    properties,
    speeds,
    osm_node_ids,
    multiplier: properties.get_weight_multiplier(),
    source_counts: Array::make(
      config.segment_speed_lookup_paths.length() + 1,
      0,
    ),
    warn_duration_update,
    fallbacks: 0,
  }
  let updated = []
  for geometry_index in 0..<data.get_number_of_geometries() {
    let id = geometry_index.reinterpret_as_uint()
    let nodes = data.get_forward_geometry(id)
    let lengths = FixedArray::makei(nodes.length() - 1, offset => {
      @geo.great_circle_distance(
        coordinates[nodes[offset].reinterpret_as_int()],
        coordinates[nodes[offset + 1].reinterpret_as_int()],
      )
    })
    for forward in [true, false] {
      let geometry = @base.GeometryID::new(id, forward)
      if updates.update_geometry(data, geometry, nodes, lengths) {
        updated.push(geometry)
      }
    }
  }
  updates.log_counts()
  updated
}

///|
fn direction_index(offset : Int32, count : Int32, forward : Bool) -> Int32 {
  if forward {
    offset
  } else {
    count - 1 - offset
  }
}

///|
fn SegmentUpdates::update_geometry(
  self : SegmentUpdates,
  data : @model.SegmentDataContainer,
  geometry : @base.GeometryID,
  nodes : @model.SegmentRange[@base.NodeID],
  lengths : FixedArray[Double],
) -> Bool raise {
  let (weights, durations, sources) = if geometry.forward {
    (
      data.get_forward_weights(geometry.id),
      data.get_forward_durations(geometry.id),
      data.get_forward_datasources(geometry.id),
    )
  } else {
    (
      data.get_reverse_weights(geometry.id),
      data.get_reverse_durations(geometry.id),
      data.get_reverse_datasources(geometry.id),
    )
  }
  let count = weights.length()
  let mut updated = false
  let log_updates = self.config.log_edge_updates_factor > 0.0
  let old_durations = if log_updates { durations.iter().to_array() } else { [] }
  // Segment lengths and node pairs are indexed in forward geometry order.
  for offset in 0..<count {
    let index = direction_index(offset, count, geometry.forward)
    let key = self.segment_key(nodes, offset, geometry.forward)
    if key.from == key.to {
      continue
    }
    if self.speeds.get(key) is Some(value) {
      let distance = lengths[offset]
      let duration = convert_segment_duration(value.speed, distance)
      let weight = match value.rate {
        None => {
          self.fallbacks += 1U
          convert_segment_weight(value.speed / 3.6, distance, self.multiplier)
        }
        Some(rate) if rate.is_finite() =>
          convert_segment_weight(rate, distance, self.multiplier)
        Some(_) => weights[index]
      }
      weights[index] = weight
      durations[index] = duration
      sources[index] = value.source
      self.source_counts[value.source.to_int()] += 1
      updated = true
    } else {
      self.source_counts[0] += 1
    }
  }
  if log_updates {
    for offset in 0..<count {
      let index = direction_index(offset, count, geometry.forward)
      // Durations follow the forward geometry order while sources follow travel order.
      let source = sources[offset].to_int()
      if source == 0 || source >= self.source_counts.length() {
        continue
      }
      let old_duration = old_durations[index].value().to_double()
      let new_duration = durations[index].value().to_double()
      if old_duration >=
        (new_duration * self.config.log_edge_updates_factor).trunc() {
        let key = self.segment_key(nodes, offset, geometry.forward)
        let path = self.config.segment_speed_lookup_paths[source - 1]
        (self.warn_duration_update)(
          "[weight updates] Edge weight update from \{old_duration / 10.0}s to \{new_duration / 10.0}s Segment: \{key.from},\{key.to} based on \{path}",
        )
      }
    }
  }
  updated
}

///|
fn SegmentUpdates::segment_key(
  self : SegmentUpdates,
  nodes : @model.SegmentRange[@base.NodeID],
  offset : Int32,
  forward : Bool,
) -> Segment {
  let first = self.osm_node_ids[nodes[offset].reinterpret_as_int()]
  let second = self.osm_node_ids[nodes[offset + 1].reinterpret_as_int()]
  if forward {
    Segment::from_osm_node_ids(first, second)
  } else {
    Segment::from_osm_node_ids(second, first)
  }
}

///|
fn SegmentUpdates::log_counts(self : SegmentUpdates) -> Unit {
  let profile_count = self.source_counts[0]
  updater_log(
    @base.LogInfo,
    "Used \{profile_count} speeds from LUA profile or input map",
  )
  for index, path in self.config.segment_speed_lookup_paths {
    let count = self.source_counts[index + 1]
    updater_log(@base.LogInfo, "Used \{count} speeds from \{path}")
  }
  if !self.properties.fallback_to_duration && self.fallbacks > 0U {
    let weight_name = self.properties.get_weight_name()
    updater_log(
      @base.LogWarning,
      "Speed values were used to update \{self.fallbacks} segments for '\{weight_name}' profile",
    )
  }
}
