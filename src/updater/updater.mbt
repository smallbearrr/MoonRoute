// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/updater/updater.hpp, src/updater/updater.cpp

///|
pub struct Updater {
  priv config : UpdaterConfig
}

///|
pub fn Updater::new(config : UpdaterConfig) -> Updater {
  let snapshot = {
    ..config,
    segment_speed_lookup_paths: config.segment_speed_lookup_paths.copy(),
    turn_penalty_lookup_paths: config.turn_penalty_lookup_paths.copy(),
  }
  { config: snapshot, }
}

///|
pub fn Updater::load_and_update_edge_expanded_graph(
  self : Updater,
  edge_based_edge_list : Array[@model.EdgeBasedEdge],
  node_weights : Array[@base.EdgeWeight],
  connectivity_checksum : @ref.Ref[UInt32],
) -> @base.EdgeID raise {
  self.load_and_update_edge_expanded_graph_with_durations(
    edge_based_edge_list,
    node_weights,
    [],
    connectivity_checksum,
  )
}

///|
pub fn Updater::load_and_update_edge_expanded_graph_with_distances(
  self : Updater,
  edge_based_edge_list : Array[@model.EdgeBasedEdge],
  node_weights : Array[@base.EdgeWeight],
  node_durations : Array[@base.EdgeDuration],
  node_distances : Array[@base.EdgeDistance],
  connectivity_checksum : @ref.Ref[UInt32],
) -> @base.EdgeID raise {
  let distances = @model.read_edge_based_node_distances(
    self.config.get_path(".osrm.enw"),
  )
  let node_count = self.load_and_update_edge_expanded_graph_with_durations(
    edge_based_edge_list, node_weights, node_durations, connectivity_checksum,
  )
  replace_array(node_distances, distances)
  node_count
}

///|
fn[T] replace_array(destination : Array[T], source : Array[T]) -> Unit {
  destination.clear()
  destination.append(source)
}

///|
pub fn Updater::load_and_update_edge_expanded_graph_with_durations(
  self : Updater,
  edges : Array[@model.EdgeBasedEdge],
  node_weights : Array[@base.EdgeWeight],
  node_durations : Array[@base.EdgeDuration],
  connectivity_checksum : @ref.Ref[UInt32],
) -> @base.EdgeID raise {
  let config = self.config
  let timer = @platform.Timer::start()
  let (weights, durations) = @model.read_edge_based_node_weights_durations(
    config.get_path(".osrm.enw"),
  )
  replace_array(node_weights, weights)
  replace_array(node_durations, durations)
  let (node_count, loaded_edges, checksum) = @model.read_edge_based_graph(
    config.get_path(".osrm.ebg"),
  )
  replace_array(edges, loaded_edges)
  connectivity_checksum.val = checksum
  let (coordinates, osm_node_ids) = @model.read_nodes(
    config.get_path(".osrm.nbg_nodes"),
  )
  let restrictions_path = config.get_path(".osrm.restrictions")
  let has_restrictions = restrictions_path != "" && config.valid_now != 0L
  let has_speeds = !config.segment_speed_lookup_paths.is_empty()
  let has_penalties = !config.turn_penalty_lookup_paths.is_empty()
  if !has_speeds && !has_penalties && !has_restrictions {
    save_datasource_names(config)
    return node_count
  }

  let speed_count = config.segment_speed_lookup_paths.length()
  if speed_count + config.turn_penalty_lookup_paths.length() > 255 {
    raise @base.exception(
      "Limit of 255 segment speed and turn penalty files each reached",
    )
  }
  if speed_count == 255 {
    raise @base.exception(
      "Limit of 254 segment speed files reached because datasource 0 is reserved for the profile",
    )
  }

  let geometry_path = config.get_path(".osrm.geometry")
  let turn_weight_path = config.get_path(".osrm.turn_weight_penalties")
  let turn_duration_path = config.get_path(".osrm.turn_duration_penalties")
  let segment_data = @model.read_segment_data_file(geometry_path)
  let node_data = @model.read_node_data(config.get_path(".osrm.ebg_nodes"))
  let turn_weights = @model.read_turn_weight_penalty(turn_weight_path)
  let turn_durations = @model.read_turn_duration_penalty(turn_duration_path)
  let properties = @model.read_profile_properties_file(
    config.get_path(".osrm.properties"),
  )
  let restrictions = if has_restrictions {
    @model.read_conditional_restrictions(restrictions_path)
  } else {
    []
  }

  let updated_segments = if has_speeds {
    let speeds = read_segment_values(config.segment_speed_lookup_paths)
    let segment_timer = @platform.Timer::start()
    let updated = update_segment_data(
      config, properties, speeds, segment_data, coordinates, osm_node_ids,
    )
    @model.write_segment_data_file(geometry_path, segment_data)
    updater_log(
      @base.LogInfo,
      "Updating segment data took \{segment_timer.stop().msec()}ms.",
    )
    updated
  } else {
    []
  }
  let penalties = read_turn_values(config.turn_penalty_lookup_paths)
  if has_penalties {
    let indices : Array[@ebg.TurnIndexBlock] = @model.read_turn_penalties_index(
      config.get_path(".osrm.turn_penalties_index"),
    )
    let updated_turns = update_turn_penalties(
      properties, penalties, indices, turn_weights, turn_durations, osm_node_ids,
    )
    mark_turn_geometries(updated_segments, updated_turns, edges, node_data)
  }
  if has_restrictions {
    if config.valid_now <= 0L {
      let message = "Given UTC time is invalid: \{config.valid_now}"
      updater_log(@base.LogError, message)
      raise @base.exception(message)
    }
    let timezoner = @ds.Timezoner::from_file(
      config.tz_file_path,
      config.valid_now,
    )
    let updated_turns = update_conditional_turns(
      turn_weights, restrictions, timezoner,
    )
    mark_turn_geometries(updated_segments, updated_turns, edges, node_data)
  }

  update_edges(
    updated_segments, edges, node_data, segment_data, node_weights, node_durations,
    turn_weights, turn_durations,
  )
  if has_penalties || has_restrictions {
    @model.write_turn_weight_penalty(turn_weight_path, turn_weights[:])
    @model.write_turn_duration_penalty(turn_duration_path, turn_durations[:])
  }
  if !has_penalties {
    debug_assert(() => {
      check_weights_consistency(edges, node_data, segment_data)
      true
    })
  }
  save_datasource_names(config)
  updater_log(@base.LogInfo, "Done reading edges in \{timer.stop().msec()}ms.")
  node_count
}

///|
fn save_datasource_names(config : UpdaterConfig) -> Unit raise {
  let sources = @model.Datasources::new()
  sources.set_source_name(0, "lua profile")
  for index, path in config.segment_speed_lookup_paths {
    sources.set_source_name((index + 1).to_byte(), file_stem(path))
  }
  @model.write_datasources_file(
    config.get_path(".osrm.datasource_names"),
    sources,
  )
}

///|
fn file_stem(path : String) -> String {
  let start = match path.rev_find("/") {
    Some(separator) => separator + 1
    None => 0
  }
  let filename = path[start:].to_owned()
  match filename.rev_find(".") {
    Some(dot) if dot > 0 && filename != ".." => filename[:dot].to_owned()
    _ => filename
  }
}

///|
fn updater_log(level : @base.LogLevel, message : String) -> Unit {
  @base.Log::new(level).write(message).flush()
}

///|
fn round_away_from_zero(value : Double) -> Double {
  let magnitude = value.abs()
  let integral = magnitude.floor()
  let rounded = if magnitude - integral >= 0.5 {
    integral + 1.0
  } else {
    integral
  }
  if value < 0.0 {
    -rounded
  } else {
    rounded
  }
}
