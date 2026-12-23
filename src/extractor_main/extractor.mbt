// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extractor.hpp, src/extractor/extractor.cpp
// Original copyright notice retained below.
//
// Copyright (c) 2017, Project OSRM contributors
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
// Redistributions of source code must retain the above copyright notice, this list
// of conditions and the following disclaimer.
// Redistributions in binary form must reproduce the above copyright notice, this
// list of conditions and the following disclaimer in the documentation and/or
// other materials provided with the distribution.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
// ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
// ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
pub struct Extractor {
  priv config : ExtractorConfig
}

///|
pub fn Extractor::new(config : ExtractorConfig) -> Extractor {
  { config, }
}

///|
pub fn Extractor::run(
  self : Extractor,
  scripting_environment : &@profile_api.ScriptingEnvironment,
) -> Int32 raise {
  self.run_with_block_profile(scripting_environment, () => None)
}

///|
/// Supply a fork-safe profile for PBF blocks, when the environment has one.
pub fn Extractor::run_with_block_profile(
  self : Extractor,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  block_profile : () -> BlockProfile? raise,
) -> Int32 raise {
  self.run_with_profile_capability(scripting_environment, block_profile, false)
}

///|
/// Runs the explicitly selected native profile through PBF decode and
/// evaluation workers when its extractor capabilities permit that route.
pub fn Extractor::run_with_pbf_fused_profile(
  self : Extractor,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  block_profile : () -> BlockProfile? raise,
) -> Int32 raise {
  self.run_with_profile_capability(scripting_environment, block_profile, true)
}

///|
fn Extractor::run_with_profile_capability(
  self : Extractor,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  block_profile : () -> BlockProfile? raise,
  pbf_fused_capability : Bool,
) -> Int32 raise {
  @base.get_instance().unmute()
  let stage_timing = @sys.fs_getenv("OSRM_EXTRACT_STAGE_TIMING") is Some("1")
  let mut stage_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let report_stage = (name : String) => {
    if stage_start is Some(start) {
      let elapsed = @bench.monotonic_clock_end(start)
      @base.Log::new(@base.LogInfo)
      .write("Stage timing: \{name} \{elapsed / 1000.0}ms")
      .flush()
      stage_start = Some(@bench.monotonic_clock_start())
    }
  }
  let report_stage_elapsed = (name : String, elapsed_microseconds : Double) => {
    if stage_timing {
      @base.Log::new(@base.LogInfo)
      .write("Stage timing: \{name} \{elapsed_microseconds / 1000.0}ms")
      .flush()
    }
  }
  let parsed = self.parse_osm_data(
    scripting_environment, block_profile, stage_timing, pbf_fused_capability,
  )
  if parsed.stage_times.used_fused_pbf_profile {
    report_stage_elapsed(
      "PBF byte-source reads",
      parsed.stage_times.pbf_source_microseconds,
    )
    report_stage_elapsed(
      "PBF fused decode, profile, and callback pipeline",
      parsed.stage_times.fused_profile_microseconds,
    )
  } else {
    report_stage_elapsed(
      "PBF reading",
      parsed.stage_times.pbf_read_microseconds,
    )
    report_stage_elapsed(
      "PBF byte-source reads",
      parsed.stage_times.pbf_source_microseconds,
    )
    report_stage_elapsed(
      "PBF decode and entity materialization",
      parsed.stage_times.pbf_decode_microseconds,
    )
    report_stage_elapsed("Lua evaluation", parsed.stage_times.lua_microseconds)
    report_stage_elapsed(
      "Cross-process result merge",
      parsed.stage_times.profile_merge_microseconds,
    )
  }
  report_stage_elapsed(
    "Node location updates",
    parsed.stage_times.node_location_microseconds,
  )
  report_stage_elapsed(
    "Extraction callbacks",
    parsed.stage_times.extraction_microseconds,
  )
  report_stage_elapsed(
    "Extraction data preparation",
    parsed.stage_times.preparation_microseconds,
  )
  report_stage_elapsed(
    "Relation and area processing",
    parsed.stage_times.relation_area_microseconds,
  )
  stage_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  if self.config.dump_nbg_graph {
    let writer = @io.TarFileWriter::new(
      self.config.get_path(".osrm.nbg"),
      @io.GenerateFingerprint,
    )
    writer.write_from("/extractor/nodes", parsed.used_nodes[:])
    writer.write_from("/extractor/edges", parsed.used_edges[:])
    writer.finish()
  }
  report_stage("Raw node-based graph output")
  parsed.used_nodes.clear()
  parsed.used_nodes.shrink_to_fit()
  stage_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  @base.Log::new(@base.LogInfo)
  .write("Generating edge-expanded graph representation")
  .flush()

  let node_factory = @ebg.NodeBasedGraphFactory::new(
    scripting_environment,
    parsed.turn_restrictions,
    parsed.unresolved_maneuver_overrides,
    parsed.osm_coordinates,
    parsed.osm_node_ids,
    parsed.edge_list[:],
    parsed.annotation_data,
  )
  parsed.edge_list.clear()
  parsed.edge_list.shrink_to_fit()
  let names = @model.read_names(self.config.get_path(".osrm.names"))
  report_stage("Node-based graph preparation and name loading")
  let segregated_edges = @guidance_analysis.find_segregated_nodes(
    node_factory, names,
  )
  report_stage("Segregated intersection classification")
  let coordinates = node_factory.get_coordinates()
  @model.write_nodes(
    self.config.get_path(".osrm.nbg_nodes"),
    coordinates,
    node_factory.get_osm_nodes(),
  )
  let graph = node_factory.get_graph()
  @model.write_compressed_node_based_graph(
    self.config.get_path(".osrm.cnbg"),
    extractor_compressed_node_edges(
      graph,
      self.config.workers().reinterpret_as_int(),
    )[:],
  )
  report_stage("Node-based graph output")
  let compressed_edges = node_factory.get_compressed_edges()
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays(
    [],
    node_factory.get_annotation_data(),
  )
  let turn_restrictions = @ebg.remove_invalid_turn_paths(
    parsed.turn_restrictions,
    graph,
  )
  let maneuver_overrides = @ebg.remove_invalid_turn_paths(
    parsed.unresolved_maneuver_overrides,
    graph,
  )
  let restriction_graph = @restriction_graph.construct_restriction_graph(
    turn_restrictions,
  )
  let edge_factory = @ebg.EdgeBasedGraphFactory::new(
    graph,
    node_data,
    compressed_edges,
    coordinates,
    names,
    segregated_edges,
    parsed.turn_lane_map,
  )
  edge_factory.run(
    scripting_environment,
    self.config.get_path(".osrm.turn_weight_penalties"),
    self.config.get_path(".osrm.turn_duration_penalties"),
    self.config.get_path(".osrm.turn_penalties_index"),
    self.config.get_path(".osrm.cnbg_to_ebg"),
    self.config.get_path(".osrm.restrictions"),
    self.config.get_path(".osrm.maneuver_overrides"),
    @restriction_graph.new_restriction_map(restriction_graph),
    @restriction_graph.new_conditional_restriction_map(restriction_graph),
    @restriction_graph.WayRestrictionMap::new(restriction_graph),
    maneuver_overrides[:],
    workers=self.config.workers(),
  )
  report_stage("edge expansion")

  let number_of_edge_based_nodes = edge_factory.get_number_of_edge_based_nodes()
  let edge_based_edges : @ds.DeallocatingVector[@model.EdgeBasedEdge] = @ds.DeallocatingVector::new_with_element_size(
    24,
  )
  edge_factory.get_edge_based_edges(edge_based_edges)
  let edge_based_segments = Ref([])
  edge_factory.get_edge_based_node_segments(edge_based_segments)
  let node_weights = Ref([])
  edge_factory.get_edge_based_node_weights(node_weights)
  let node_durations = Ref([])
  edge_factory.get_edge_based_node_durations(node_durations)
  let node_distances = Ref([])
  edge_factory.get_edge_based_node_distances(node_distances)
  let edge_connectivity_checksum = edge_factory.get_connectivity_checksum()

  extractor_process_guidance_turns(
    self,
    scripting_environment,
    graph,
    node_data,
    coordinates,
    compressed_edges,
    restriction_graph,
    names,
    parsed.turn_lane_map,
  )
  report_stage("Turn annotation and turn-data output")
  @model.write_segment_data_file(
    self.config.get_path(".osrm.geometry"),
    compressed_edges.to_segment_data(),
  )
  @model.write_edge_based_node_weights_durations_distances(
    self.config.get_path(".osrm.enw"),
    node_weights.val.map(weight => weight.value())[:],
    node_durations.val.map(duration => duration.value())[:],
    node_distances.val.map(distance => distance.value())[:],
  )
  report_stage("Geometry and edge-based node weight output")

  stage_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let component_spatial_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let component_labeled_data = extractor_find_components(
    self.config.small_component_size,
    number_of_edge_based_nodes.to_uint(),
    edge_based_edges,
    edge_based_segments.val,
    node_data,
  )
  report_stage("Component labeling")
  stage_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let tree = extractor_build_rtree(self, edge_based_segments.val, coordinates)
  ignore(tree)
  report_stage("Spatial index")
  if component_spatial_start is Some(start) {
    report_stage_elapsed(
      "Component labeling and spatial index",
      @bench.monotonic_clock_end(start),
    )
  }
  stage_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  @model.write_node_data(
    self.config.get_path(".osrm.ebg_nodes"),
    component_labeled_data,
  )
  report_stage("Edge-based node output")

  stage_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let edge_array : Array[@model.EdgeBasedEdge] = Array::make(
    edge_based_edges.size(),
    @model.EdgeBasedEdge::new(),
  )
  for index in 0..<edge_based_edges.size() {
    edge_array[index] = edge_based_edges.get(index)
  }
  @model.write_edge_based_graph(
    self.config.get_path(".osrm.ebg"),
    number_of_edge_based_nodes.to_uint(),
    edge_array[:],
    edge_connectivity_checksum,
  )
  report_stage("Edge-based graph output")
  0
}

///|
struct ExtractorInput {
  reader : @io.FileReader
  size : Int64
  mut position : Int64
  measure_reads : Bool
  mut source_read_microseconds : Double
}

///|
pub impl @osmium.ByteSource for ExtractorInput with fn read(self, maximum) {
  if self.position >= self.size {
    return None
  }
  let remaining = self.size - self.position
  let count = if remaining > maximum.to_int64() {
    maximum
  } else {
    remaining.to_int()
  }
  let start = if self.measure_reads {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let bytes = self.reader.read_bytes(count)
  if start is Some(started) {
    self.source_read_microseconds += @bench.monotonic_clock_end(started)
  }
  self.position += count.to_int64()
  Some(bytes)
}

///|
fn ExtractorInput::new(
  path : String,
  measure_reads : Bool,
) -> ExtractorInput raise {
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  let size = reader.get_size()
  { reader, size, position: 0L, measure_reads, source_read_microseconds: 0.0, }
}

///|
fn ExtractorInput::is_pbf(self : Self) -> Bool raise {
  let head = self.reader.read_bytes(self.size.min(4L).to_int())
  self.reader.seek(0L)
  (@osmium.detect_format("", head[:]) is Pbf) catch {
    _ => false
  }
}

///|
priv struct ParsedOSMData {
  stage_times : ExtractorStageTimes
  turn_lane_map : @model.LaneDescriptionMap
  turn_restrictions : Array[@model.TurnRestriction]
  unresolved_maneuver_overrides : Array[@model.UnresolvedManeuverOverride]
  osm_coordinates : Array[@geo.Coordinate]
  osm_node_ids : @model.PackedOSMIDs
  edge_list : Array[@model.NodeBasedEdge]
  annotation_data : Array[@model.NodeBasedEdgeAnnotation]
  used_nodes : Array[@model.QueryNode]
  used_edges : Array[@model.NodeBasedEdge]
}

///|
priv struct ExtractorStageTimes {
  used_fused_pbf_profile : Bool
  fused_profile_microseconds : Double
  pbf_read_microseconds : Double
  pbf_source_microseconds : Double
  pbf_decode_microseconds : Double
  lua_microseconds : Double
  profile_merge_microseconds : Double
  node_location_microseconds : Double
  extraction_microseconds : Double
  preparation_microseconds : Double
  relation_area_microseconds : Double
}

///|
fn Extractor::parse_osm_data(
  self : Extractor,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  block_profile : () -> BlockProfile? raise,
  stage_timing : Bool,
  pbf_fused_capability : Bool,
  encode_worker_result~ : (
    @osmium.Buffer,
    Array[@profile_api.ExtractionWay],
    Array[(Int64, @osm_ext.Obstacle)],
    Int32,
  ) -> Bytes? raise = (buffer, ways, obstacles, capacity) => {
    encode_fused_block_results(buffer, ways, obstacles, capacity)
  },
) -> ParsedOSMData raise {
  let profile_properties = @profile_api.ScriptingEnvironment::get_profile_properties(
    scripting_environment,
  )
  let timestamp_path = self.config.get_path(".osrm.timestamp")
  let header_input = ExtractorInput::new(self.config.input_path, stage_timing)
  defer (header_input.reader.close() catch { _ => () })
  let header_reader = @osmium.Reader::new(
    header_input,
    entities=@osmium.EntityBits::nothing(),
  )
  let source_timestamp = header_reader
    .header()
    .get("osmosis_replication_timestamp")
  let data_timestamp = if self.config.data_version == "osmosis" {
    source_timestamp
  } else {
    self.config.data_version
  }
  @model.write_timestamp(timestamp_path, data_timestamp)

  let extraction = @ebg.ExtractionContainers::new()
  let classes_map : Map[String, @model.ClassData] = Map([])
  let lane_description_map = @ds.ConcurrentIDMap::new()
  let callbacks = ExtractorCallbacks::new(
    extraction, classes_map, lane_description_map, profile_properties,
  )
  let restrictions = @profile_api.ScriptingEnvironment::get_restrictions(
    scripting_environment,
  )
  let restriction_parser = @profile_api.RestrictionParser::new(
    profile_properties.use_turn_restrictions,
    self.config.parse_conditionals,
    restrictions,
  )
  let maneuver_override_parser = @profile_api.ManeuverOverrideRelationParser::new()

  let relation_types = @profile_api.ScriptingEnvironment::get_relations(
    scripting_environment,
  )
  let state = @profile_api.ScriptingEnvironment::state(scripting_environment)
  let area_manager = state.area_manager
  let workers = self.config.workers()
  let mut relation_area_microseconds = 0.0
  if !relation_types.is_empty() || area_manager.is_enabled() {
    let relation_start = if stage_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    let relation_filter = @osmium.TagsFilter::new(false)
    for relation_type in relation_types {
      relation_filter.add_rule(
        true,
        @osmium.TagMatcher::key_value("type", relation_type),
      )
    }
    let relation_input = ExtractorInput::new(
      self.config.input_path,
      stage_timing,
    )
    defer (relation_input.reader.close() catch { _ => () })
    @osmium.for_each_relation_buffer(
      relation_input,
      workers~,
      read_meta=self.config.use_metadata,
      buffer => {
        for item in buffer.iter() {
          if item is Relation(relation) &&
            @osmium.match_any_of(relation.tags, relation_filter) {
            state.relations_stash.add_relation(relation)
          }
        }
        if area_manager.is_enabled() {
          let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
          @profile_api.ScriptingEnvironment::process_relation(
            scripting_environment, results,
          )
        }
      },
    )
    if relation_start is Some(start) {
      relation_area_microseconds += @bench.monotonic_clock_end(start)
    }
  }

  let data_input = ExtractorInput::new(self.config.input_path, stage_timing)
  defer (data_input.reader.close() catch { _ => () })
  let parallel_profile = if workers > 1U &&
    @sys.shm_process_id() > 0 &&
    !area_manager.is_enabled() &&
    !@profile_api.ScriptingEnvironment::has_location_dependent_data(
      scripting_environment,
    ) &&
    (
      !@profile_api.ScriptingEnvironment::needs_way_locations(
        scripting_environment,
      ) ||
      !pbf_fused_capability
    ) &&
    !@profile_api.ScriptingEnvironment::observes_nodes_for_driving_side(
      scripting_environment,
    ) &&
    data_input.is_pbf() {
    block_profile()
  } else {
    None
  }
  let cache_locations = @profile_api.ScriptingEnvironment::needs_way_locations(
      scripting_environment,
    ) &&
    self.config.use_locations_cache
  let fused_profile = if pbf_fused_capability &&
    parallel_profile is Some(_) &&
    !self.config.use_metadata &&
    !cache_locations &&
    !@profile_api.ScriptingEnvironment::needs_way_locations(
      scripting_environment,
    ) {
    parallel_profile
  } else {
    None
  }
  let reader = if fused_profile is None {
    Some(@osmium.Reader::new(data_input, read_meta=self.config.use_metadata))
  } else {
    None
  }
  defer (if reader is Some(reader) { reader.close() })
  let locations = @osmium.LocationIndex::new()
  let location_handler = @osmium.NodeLocationsForWays::new(locations)
  location_handler.ignore_errors()
  let mut node_count = 0
  let mut way_count = 0
  let mut restriction_count = 0
  let mut pbf_read_microseconds = 0.0
  let mut fused_profile_microseconds = 0.0
  let profile_merge_microseconds = Ref(0.0)
  let mut lua_microseconds = 0.0
  let mut node_location_microseconds = 0.0
  let mut extraction_microseconds = 0.0
  let profile_lua_microseconds = if stage_timing {
    Some(Ref(0.0))
  } else {
    None
  }
  let read_pbf_block = () => {
    let timer = if stage_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    let result = match reader {
      Some(reader) => reader.read()
      None => None
    }
    if timer is Some(start) {
      pbf_read_microseconds += @bench.monotonic_clock_end(start)
    }
    result
  }
  fn prepare_block(buffer : @osmium.Buffer) -> Unit raise {
    let timer = if stage_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    @profile_api.ScriptingEnvironment::observe_nodes_for_driving_side(
      scripting_environment, buffer,
    )
    if cache_locations {
      @osmium.apply(buffer, location_handler)
    }
    if timer is Some(start) {
      node_location_microseconds += @bench.monotonic_clock_end(start)
    }
  }
  fn process_block(results : @profile_api.ScriptingResults) -> Unit raise {
    let timer = if stage_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    @profile_api.ScriptingEnvironment::process_elements(
      scripting_environment, results, restriction_parser, maneuver_override_parser,
    )
    if timer is Some(start) {
      lua_microseconds += @bench.monotonic_clock_end(start)
    }
  }
  fn consume_block(results : @profile_api.ScriptingResults) -> Unit raise {
    let timer = if stage_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    for (input_node, output_node) in results.resulting_nodes {
      callbacks.process_node(input_node, output_node)
      node_count += 1
    }
    for (input_way, output_way) in results.resulting_ways {
      callbacks.process_way(input_way, output_way)
      way_count += 1
    }
    for restriction in results.resulting_restrictions {
      callbacks.process_restriction(restriction)
      restriction_count += 1
    }
    for maneuver_override in results.resulting_maneuver_overrides {
      callbacks.process_maneuver_override(maneuver_override)
    }
    if timer is Some(start) {
      extraction_microseconds += @bench.monotonic_clock_end(start)
    }
  }
  if fused_profile is Some(profile) {
    let diagnose = @sys.fs_getenv("MOONROUTE_PBF_TIMING") is Some("1")
    let direct_node_replay = !(@sys.fs_getenv("MOONROUTE_PBF_WRAPPED_NODES")
      is Some("1"))
    let mut decode_us = 0.0
    let mut ordered_us = 0.0
    let mut way_wrappers = 0
    let mut way_refs = 0
    let mut way_tail_copy_us = 0.0
    let mut way_wrapper_us = 0.0
    let mut way_ref_rebuild_us = 0.0
    let mut way_rebuild_us = 0.0
    let timer = if stage_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    let stats = @osmium.for_each_pbf_transformed(
      data_input,
      workers~,
      read_meta=false,
      result_capacity=profile.result_capacity,
      buffer => {
        let (ways, obstacles) = (profile.evaluate)(buffer)
        encode_worker_result(buffer, ways, obstacles, profile.result_capacity)
      },
      payload => {
        let decode_start = if diagnose {
          Some(@bench.monotonic_clock_start())
        } else {
          None
        }
        let decoded = Some(
          decode_fused_block_results(
            payload,
            direct_nodes=direct_node_replay,
            measure_way_timing=diagnose,
          ),
        ) catch {
          _ => None
        }
        if decode_start is Some(start) {
          decode_us += @bench.monotonic_clock_end(start)
        }
        match decoded {
          None => false
          Some(block) => {
            let ordered_start = if diagnose {
              Some(@bench.monotonic_clock_start())
            } else {
              None
            }
            for (id, obstacle) in block.obstacles {
              state.obstacle_map.emplace_osm(
                @base.to_alias(id.reinterpret_as_uint64()),
                obstacle,
              )
            }
            process_block(block.callbacks)
            way_wrappers += block.way_wrappers
            way_refs += block.way_refs
            way_tail_copy_us += block.way_tail_copy_us
            way_wrapper_us += block.way_wrapper_us
            way_ref_rebuild_us += block.way_ref_rebuild_us
            way_rebuild_us += block.way_rebuild_us
            if block.nodes is Some(nodes) {
              callbacks.replay_fused_nodes(nodes)
              node_count += nodes.count
            }
            consume_block(block.callbacks)
            if ordered_start is Some(start) {
              ordered_us += @bench.monotonic_clock_end(start)
            }
            true
          }
        }
      },
      buffer => {
        prepare_block(buffer)
        let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
        process_block(results)
        consume_block(results)
      },
    )
    (profile.on_stats)(stats)
    if timer is Some(start) {
      fused_profile_microseconds += @bench.monotonic_clock_end(start)
    }
    if diagnose {
      let rss = @sys.peak_resident_memory_bytes().unwrap_or(0UL)
      @base.Log::new(@base.LogInfo)
      .write(
        "PBF parent timing decode_us=\{decode_us} ordered_us=\{ordered_us} peak_rss_bytes=\{rss} node_wrappers_skipped=\{callbacks.node_wrappers_skipped} query_nodes_submitted=\{callbacks.query_nodes_submitted} way_wrappers=\{way_wrappers} way_refs=\{way_refs} way_tail_copy_us=\{way_tail_copy_us} way_wrapper_us=\{way_wrapper_us} way_ref_rebuild_us=\{way_ref_rebuild_us} way_rebuild_us=\{way_rebuild_us}",
      )
      .flush()
    }
    @base.Log::new(@base.LogDebug)
    .write(
      "PBF fused profile stats blobs=\{stats.blob_count} batches=\{stats.batch_count} worker_attempts=\{stats.worker_attempts} worker_results=\{stats.worker_results} parent_fallbacks=\{stats.parent_fallbacks} serial_blocks=\{stats.serial_blocks} empty_blocks=\{stats.empty_blocks} capacity_failures=\{stats.capacity_failures}",
    )
    .flush()
  } else if parallel_profile is Some(profile) {
    process_pbf_blocks(
      read_pbf_block,
      workers,
      profile,
      state,
      prepare_block,
      process_block,
      consume_block,
      profile_lua_microseconds,
      if stage_timing {
        Some(profile_merge_microseconds)
      } else {
        None
      },
    )
    if profile_lua_microseconds is Some(elapsed) {
      lua_microseconds += elapsed.val
    }
  } else {
    while read_pbf_block() is Some(buffer) {
      prepare_block(buffer)
      let results = @profile_api.ScriptingResults::new(osmium_buffer=buffer)
      process_block(results)
      consume_block(results)
    }
  }
  let pbf_source_microseconds = data_input.source_read_microseconds
  let pbf_decode_microseconds = (pbf_read_microseconds - pbf_source_microseconds).max(
    0.0,
  )

  if area_manager.number_of_ways + area_manager.number_of_relations > 0 {
    let area_start = if stage_timing {
      Some(@bench.monotonic_clock_start())
    } else {
      None
    }
    area_manager.prepare_for_lookup()
    let area_input = ExtractorInput::new(self.config.input_path, stage_timing)
    defer (area_input.reader.close() catch { _ => () })
    let area_reader = @osmium.Reader::new(
      area_input,
      entities=@osmium.EntityBits::way(),
      read_meta=self.config.use_metadata,
    )
    let area_handler = area_manager.handler()
    let area_locations = @osmium.LocationIndex::new()
    if self.config.use_locations_cache {
      for node in extraction.all_nodes_list {
        area_locations.set(
          @base.from_alias(node.node_id).reinterpret_as_int64(),
          @osmium.Location::new(
            lon=@geo.to_floating_longitude(node.lon).0,
            lat=@geo.to_floating_latitude(node.lat).0,
          ),
        )
      }
    }
    let area_location_handler = @osmium.NodeLocationsForWays::new(
      area_locations,
    )
    while area_reader.read() is Some(buffer) {
      if self.config.use_locations_cache {
        @osmium.apply(buffer, area_location_handler)
      }
      @osmium.apply(buffer, area_handler)
    }

    let mesher = @area_mesh.AreaMesher::new()
    mesher.area_walking_speed = profile_properties.area_walking_speed
    mesher.area_simplify_threshold = profile_properties.area_simplify_threshold
    mesher.emit_visibility_graph = profile_properties.area_emit_visibility_graph
    mesher.init(area_manager, extraction)
    let area_buffer_reader = @area_mesh.BufferReader::new(area_manager.buffer())
    while area_buffer_reader.read() is Some(buffer) {
      let output_buffer = @osmium.Buffer::new()
      mesher.mesh_buffer(buffer, output_buffer, state.relations_stash)
      let results = @profile_api.ScriptingResults::new(
        osmium_buffer=output_buffer,
      )
      @profile_api.ScriptingEnvironment::process_elements(
        scripting_environment, results, restriction_parser, maneuver_override_parser,
      )
      for (input_node, output_node) in results.resulting_nodes {
        callbacks.process_node(input_node, output_node)
      }
      for (input_way, output_way) in results.resulting_ways {
        callbacks.process_way(input_way, output_way)
      }
      for restriction in results.resulting_restrictions {
        callbacks.process_restriction(restriction)
      }
      for maneuver_override in results.resulting_maneuver_overrides {
        callbacks.process_maneuver_override(maneuver_override)
      }
    }
    mesher.collector().finalize()
    self.write_open_areas(mesher.collector().polygons())
    if area_start is Some(start) {
      relation_area_microseconds += @bench.monotonic_clock_end(start)
    }
  }

  if !cache_locations &&
    @profile_api.ScriptingEnvironment::needs_way_locations(
      scripting_environment,
    ) {
    @base.UnbufferedLog::new(@base.LogWarning)
    .write(
      "The node locations cache is disabled, so ways cannot be placed by their coordinates. Location-dependent tags and the driving side index will not answer for any way.",
    )
    .flush()
  }
  @base.Log::new(@base.LogInfo)
  .write(
    "Raw input contains \{node_count} nodes, \{way_count} ways, and \{@profile_api.ScriptingEnvironment::state(scripting_environment).relations_stash.get_relations_num()} relations, \{restriction_count} restrictions",
  )
  .flush()

  if extraction.all_edges_list.is_empty() {
    raise @base.exception(
      "There are no edges remaining after parsing." +
      @base.source_ref("src/extractor/extractor.cpp", 786),
    )
  }
  let preparation_start = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  extraction.prepare_data(
    scripting_environment,
    self.config.get_path(".osrm.names"),
  )
  let preparation_microseconds = match preparation_start {
    Some(start) => @bench.monotonic_clock_end(start)
    None => 0.0
  }
  let class_names = @profile_api.ScriptingEnvironment::get_class_names(
    scripting_environment,
  )
  assign_class_names(classes_map, class_names, profile_properties)
  let excludable_classes = @profile_api.ScriptingEnvironment::get_excludable_classes(
    scripting_environment,
  )
  assign_excludable_classes(classes_map, excludable_classes, profile_properties)
  @model.write_profile_properties_file(
    self.config.get_path(".osrm.properties"),
    profile_properties,
  )

  let osm_coordinates : Array[@geo.Coordinate] = []
  let osm_node_ids = @model.PackedOSMIDs::new()
  for node in extraction.used_nodes {
    @model.checkPackedOSMNodeIdFits(node.node_id)
    osm_coordinates.push(@geo.Coordinate::new(node.lon, node.lat))
    osm_node_ids.push_back(node.node_id)
  }
  {
    stage_times: {
      used_fused_pbf_profile: fused_profile is Some(_),
      fused_profile_microseconds,
      pbf_read_microseconds,
      pbf_source_microseconds,
      pbf_decode_microseconds,
      lua_microseconds,
      profile_merge_microseconds: profile_merge_microseconds.val,
      node_location_microseconds,
      extraction_microseconds,
      preparation_microseconds,
      relation_area_microseconds,
    },
    turn_lane_map: lane_description_map,
    turn_restrictions: extraction.turn_restrictions,
    unresolved_maneuver_overrides: extraction.internal_maneuver_overrides,
    osm_coordinates,
    osm_node_ids,
    edge_list: extraction.used_edges,
    annotation_data: extraction.all_edges_annotation_data_list,
    used_nodes: extraction.used_nodes,
    used_edges: extraction.used_edges,
  }
}

///|
impl @ds.RTreeEdgeData for ExtractorOpenAreaTreeSegment with fn endpoints(self) {
  (self.data.u, self.data.v)
}

///|
impl @ds.RTreeEdgeData for ExtractorOpenAreaTreeSegment with fn mask_directions(
  self,
  _,
  _,
) {
  self
}

///|
impl @ds.RTreeEdgeData for ExtractorOpenAreaTreeSegment with fn byte_width() {
  32
}

///|
impl @ds.RTreeEdgeData for ExtractorOpenAreaTreeSegment with fn to_bytes(self) {
  @io.Bytewise::to_bytes(self.data)
}

///|
impl @ds.RTreeEdgeData for ExtractorOpenAreaTreeSegment with fn from_bytes(
  bytes,
) {
  { data: @io.Bytewise::from_bytes(bytes), }
}

///|
priv struct ExtractorOpenAreaTreeSegment {
  data : @model.AreaPolygonSegment
}

///|
fn Extractor::write_open_areas(
  self : Extractor,
  polygons : Array[@area_core.PolygonRecord],
) -> Unit raise {
  if polygons.is_empty() {
    for
      suffix in [
        ".osrm.openareas", ".osrm.openareas.ramIndex", ".osrm.openareas.fileIndex",
      ] {
      let path = self.config.get_path(suffix)
      if @sys.is_regular_file(path) {
        @sys.fileio_remove(path)
      }
    }
    return
  }

  let areas : Array[@model.AreaPolygonSegment] = []
  let bbox_corners : Array[@geo.Coordinate] = []
  let vertices : Array[@geo.Coordinate] = []
  let ring_lengths : Array[UInt32] = []
  for polygon in polygons {
    let vertices_offset = vertices.length().to_uint()
    let rings_offset = ring_lengths.length().to_uint()
    let append_ring = (ring : Array[@osmium.NodeRef]) => {
      for node in ring {
        vertices.push(
          @geo.Coordinate::from_floating(
            @geo.FloatLongitude(node.location.lon()),
            @geo.FloatLatitude(node.location.lat()),
          ),
        )
      }
      ring_lengths.push(ring.length().to_uint())
    }
    append_ring(polygon.boundary_vertices)
    for obstacle in polygon.obstacle_rings {
      append_ring(obstacle)
    }

    let first = vertices[vertices_offset.to_int()]
    let mut south_west = first
    let mut north_east = first
    let boundary_end = vertices_offset.to_int() +
      polygon.boundary_vertices.length()
    for index in vertices_offset.to_int()..<boundary_end {
      let vertex = vertices[index]
      if vertex.lon < south_west.lon {
        south_west = { ..south_west, lon: vertex.lon, }
      }
      if vertex.lat < south_west.lat {
        south_west = { ..south_west, lat: vertex.lat, }
      }
      if vertex.lon > north_east.lon {
        north_east = { ..north_east, lon: vertex.lon, }
      }
      if vertex.lat > north_east.lat {
        north_east = { ..north_east, lat: vertex.lat, }
      }
    }
    let u = bbox_corners.length().to_uint()
    bbox_corners.push(south_west)
    let v = bbox_corners.length().to_uint()
    bbox_corners.push(north_east)
    areas.push({
      u,
      v,
      vertices_offset,
      num_vertices: vertices.length().to_uint() - vertices_offset,
      rings_offset,
      num_rings: ring_lengths.length().to_uint() - rings_offset,
      walking_speed: polygon.walking_speed,
    })
  }

  @model.write_open_areas(
    self.config.get_path(".osrm.openareas"),
    areas[:],
    bbox_corners[:],
    vertices[:],
    ring_lengths[:],
  )
  let tree = @ds.StaticRTree::build_file(
    areas.map(area => ExtractorOpenAreaTreeSegment::{ data: area, })[:],
    @base.VectorView::new(bbox_corners),
    self.config.get_path(".osrm.openareas.fileIndex"),
  )
  @model.write_ram_index(
    self.config.get_path(".osrm.openareas.ramIndex"),
    tree,
    name="/common/open_areas/rtree",
  )
}

///|
fn assign_class_names(
  classes_map : Map[String, @model.ClassData],
  class_names : Array[String],
  properties : @model.ProfileProperties,
) -> Unit raise {
  if !class_names.is_empty() {
    for name in class_names {
      if !@model.isValidClassName(name) {
        raise @base.exception(
          "Invalid class name \{name} only [a-Z0-9] allowed.",
        )
      }
      if !classes_map.contains(name) {
        let index = classes_map.length()
        if index > @model.MAX_CLASS_INDEX.to_int() {
          raise @base.exception(
            "Maximum number of classes is \{@model.MAX_CLASS_INDEX.to_int() + 1}",
          )
        }
        classes_map[name] = @model.getClassData(index)
      }
    }
    for name, _ in classes_map {
      if !class_names.contains(name) {
        raise @base.exception("Profile used unknown class name: \{name}")
      }
    }
  }
  for name, class_data in classes_map {
    for index in @model.getClassIndexes(class_data) {
      properties.set_class_name(index, name)
    }
  }
}

///|
fn assign_excludable_classes(
  classes_map : Map[String, @model.ClassData],
  combinations : Array[Array[String]],
  properties : @model.ProfileProperties,
) -> Unit raise {
  if combinations.length() > @model.MAX_EXCLUDABLE_CLASSES.to_int() {
    raise @base.exception(
      "Only \{@model.MAX_EXCLUDABLE_CLASSES.to_int()} excludable combinations allowed.",
    )
  }
  properties.set_excludable_classes(0, 0)
  let mut combination_index = 1
  for combination in combinations {
    let mut mask : @model.ClassData = 0
    for name in combination {
      match classes_map.get(name) {
        Some(class_data) => mask = mask | class_data
        None =>
          @base.Log::new(@base.LogWarning)
          .write(
            "Unknown class name \{name} in excludable combination. Ignoring.",
          )
          .flush()
      }
    }
    if mask > 0 {
      properties.set_excludable_classes(combination_index, mask)
      combination_index += 1
    }
  }
}

///|
fn extractor_compressed_node_edges(
  graph : @model.NodeBasedDynamicGraph,
  workers : Int32,
) -> Array[@model.CompressedNodeBasedGraphEdge] raise {
  let number_of_nodes = @model.get_number_of_nodes(graph)
  if workers <= 1 || number_of_nodes < 50_000 {
    let edges : Array[@model.CompressedNodeBasedGraphEdge] = []
    for node in 0..<number_of_nodes {
      let source = node.reinterpret_as_uint()
      let first = @model.begin_edges(graph, source)
      let last = @model.end_edges(graph, source)
      for edge in first..<last {
        let edge_id = edge.reinterpret_as_uint()
        edges.push({ source, target: @model.get_target(graph, edge_id), })
      }
    }
    return edges
  }
  let offsets = Array::make(number_of_nodes + 1, 0)
  for node in 0..<@model.get_number_of_nodes(graph) {
    let source = node.reinterpret_as_uint()
    offsets[node + 1] = offsets[node] +
      @model.end_edges(graph, source) -
      @model.begin_edges(graph, source)
  }
  let edge_count = offsets[number_of_nodes]
  let output = @sys.ForkJoinBuffer::new(edge_count.max(number_of_nodes), 8)
  defer output.close()
  @sys.fork_join(number_of_nodes, output, workers~, (start, end, shared) => {
    for node in start..<end {
      let source = node.reinterpret_as_uint()
      let mut output_index = offsets[node]
      let first = @model.begin_edges(graph, source)
      let last = @model.end_edges(graph, source)
      for edge in first..<last {
        let edge_id = edge.reinterpret_as_uint()
        shared.set_int(output_index, source.reinterpret_as_int())
        let target = @model.get_target(graph, edge_id)
        shared.set_int(output_index, target.reinterpret_as_int(), offset=4)
        output_index += 1
      }
    }
  })
  let edges : Array[@model.CompressedNodeBasedGraphEdge] = Array::make(
    edge_count,
    { source: 0U, target: 0U, },
  )
  for index in 0..<edge_count {
    edges[index] = {
      source: output.get_int(index).reinterpret_as_uint(),
      target: output.get_int(index, offset=4).reinterpret_as_uint(),
    }
  }
  edges
}

///|
fn extractor_process_guidance_turns(
  self : Extractor,
  scripting_environment : &@profile_api.ScriptingEnvironment,
  graph : @model.NodeBasedDynamicGraph,
  node_data : @model.EdgeBasedNodeDataContainer,
  coordinates : Array[@geo.Coordinate],
  compressed_edges : @model.CompressedEdgeContainer,
  restriction_graph : @restriction_graph.RestrictionGraph,
  names : @model.StringTable,
  lane_description_map : @model.LaneDescriptionMap,
) -> Unit raise {
  let obstacle_map = @profile_api.ScriptingEnvironment::state(
      scripting_environment,
    ).obstacle_map
  obstacle_map.sort()
  let suffixes = @model.SuffixTable::SuffixTable(
    @profile_api.ScriptingEnvironment::get_name_suffix_list(
      scripting_environment,
    ),
  )
  let turn_lanes = @model.transformTurnLaneMapIntoArrays(lane_description_map)
  let lane_data_map : @model.LaneDataIdMap = []
  let turn_data = @model.TurnDataContainer::new()
  let bearing_by_node : @guidance_analysis.BearingClassesVector = []
  let bearing_class_map : @guidance_analysis.BearingClassesMap = @ds.ConcurrentIDMap::new()
  let entry_class_map : @guidance_analysis.EntryClassesMap = @ds.ConcurrentIDMap::new()
  let checksum = Ref(0U)
  @guidance_analysis.annotate_turns(
    graph,
    node_data,
    coordinates,
    compressed_edges,
    obstacle_map,
    @restriction_graph.new_restriction_map(restriction_graph),
    @restriction_graph.WayRestrictionMap::new(restriction_graph),
    names,
    suffixes,
    turn_lanes,
    lane_description_map,
    lane_data_map,
    turn_data,
    bearing_by_node,
    bearing_class_map,
    entry_class_map,
    checksum,
    workers=self.config.workers().reinterpret_as_int(),
  )

  let bearing_classes = Array::make(
    bearing_class_map.data.length(),
    @model.BearingClass::new(),
  )
  for bearing_class, id in bearing_class_map.data {
    bearing_classes[id.reinterpret_as_int()] = bearing_class
  }
  let entry_classes = Array::make(
    entry_class_map.data.length(),
    @model.EntryClass::EntryClass(),
  )
  for entry_class, id in entry_class_map.data {
    entry_classes[id.reinterpret_as_int()] = entry_class
  }
  let bearings = @model.IntersectionBearingsContainer::new(
    bearing_by_node, bearing_classes,
  )
  @model.write_intersections(
    self.config.get_path(".osrm.icd"),
    bearings,
    entry_classes[:],
  )
  @model.write_turn_lane_data(
    self.config.get_path(".osrm.tld"),
    lane_data_map[:],
  )
  let turn_lane_descriptions = @model.transformTurnLaneMapIntoArrays(
    lane_description_map,
  )
  @model.write_turn_lane_descriptions(
    self.config.get_path(".osrm.tls"),
    turn_lane_descriptions.offsets[:],
    turn_lane_descriptions.masks[:],
  )
  @model.write_turn_data(
    self.config.get_path(".osrm.edges"),
    turn_data,
    checksum.val,
  )
}

///|
struct ExtractorTarjanGraph {
  offsets : Array[Int32]
  targets : Array[UInt32]
}

///|
pub impl @model.TarjanGraph for ExtractorTarjanGraph with fn get_number_of_nodes(
  self,
) {
  self.offsets.length() - 1
}

///|
pub impl @model.TarjanGraph for ExtractorTarjanGraph with fn get_adjacent_edge_range(
  self,
  node,
) {
  @base.VectorView::new(
    self.targets,
    offset=self.offsets[node.to_int()],
    length=self.offsets[node.to_int() + 1] - self.offsets[node.to_int()],
  ).data()
}

///|
pub impl @model.TarjanGraph for ExtractorTarjanGraph with fn get_target(
  self,
  edge,
) {
  edge
}

///|
fn extractor_find_components(
  small_component_size : UInt32,
  number_of_edge_based_nodes : UInt32,
  edge_list : @ds.DeallocatingVector[@model.EdgeBasedEdge],
  node_segments : Array[@model.EdgeBasedNodeSegment],
  nodes_container : @model.EdgeBasedNodeDataContainer,
) -> @model.EdgeBasedNodeDataContainer {
  let edges : Array[@ds.InputEdge[@ds.NoEdgeData]] = []
  for index in 0..<edge_list.size() {
    let edge = edge_list.get(index)
    if edge.data.forward {
      edges.push({
        source: edge.source,
        target: edge.target,
        data: @ds.NoEdgeData::NoEdgeData,
      })
    }
    if edge.data.backward {
      edges.push({
        source: edge.target,
        target: edge.source,
        data: @ds.NoEdgeData::NoEdgeData,
      })
    }
  }
  for segment in node_segments {
    if segment.reverse_segment_id.enabled {
      edges.push({
        source: segment.forward_segment_id.id,
        target: segment.reverse_segment_id.id,
        data: @ds.NoEdgeData::NoEdgeData,
      })
      edges.push({
        source: segment.reverse_segment_id.id,
        target: segment.forward_segment_id.id,
        data: @ds.NoEdgeData::NoEdgeData,
      })
    }
  }
  edges.sort()
  edges.dedup()
  let offsets = Array::make(number_of_edge_based_nodes.to_int() + 1, 0)
  let targets = Array::make(edges.length(), 0U)
  for index in 0..<edges.length() {
    let edge = edges[index]
    offsets[edge.source.to_int() + 1] += 1
    targets[index] = edge.target
  }
  for node in 0..<number_of_edge_based_nodes.to_int() {
    offsets[node + 1] += offsets[node]
  }
  let component_graph = ExtractorTarjanGraph::{ offsets, targets, }
  let component_search = @model.TarjanSCC::new(component_graph)
  component_search.run()

  let nodes : Array[@model.EdgeBasedNode] = []
  for node_index in 0..<nodes_container.number_of_nodes().reinterpret_as_int() {
    let node_id = node_index.reinterpret_as_uint()
    let component_id = component_search.get_component_id(node_id)
    let size = component_search.get_component_size(component_id)
    let node = nodes_container.get_node(node_id)
    nodes.push({
      ..node,
      component_id: {
        id: component_id + 1U,
        is_tiny: size < small_component_size,
      },
    })
  }
  let annotations : Array[@model.NodeBasedEdgeAnnotation] = []
  for
    annotation_index in 0..<nodes_container
    .number_of_annotations()
    .reinterpret_as_int() {
    annotations.push(
      nodes_container.get_annotation(annotation_index.reinterpret_as_uint()),
    )
  }
  @model.EdgeBasedNodeDataContainer::from_arrays(nodes, annotations)
}

///|
struct ExtractorRTreeSegment {
  data : @model.EdgeBasedNodeSegment
}

///|
pub impl @ds.RTreeEdgeData for ExtractorRTreeSegment with fn endpoints(self) {
  (self.data.u, self.data.v)
}

///|
pub impl @ds.RTreeEdgeData for ExtractorRTreeSegment with fn mask_directions(
  self,
  forward,
  backward,
) {
  {
    data: {
      ..self.data,
      forward_segment_id: @base.SegmentID::new(
        self.data.forward_segment_id.id,
        self.data.forward_segment_id.enabled && forward,
      ),
      reverse_segment_id: @base.SegmentID::new(
        self.data.reverse_segment_id.id,
        self.data.reverse_segment_id.enabled && backward,
      ),
    },
  }
}

///|
pub impl @ds.RTreeEdgeData for ExtractorRTreeSegment with fn byte_width() {
  20
}

///|
pub impl @ds.RTreeEdgeData for ExtractorRTreeSegment with fn to_bytes(self) {
  let bytes = @buffer.Buffer()
  bytes.write_uint_le(
    self.data.forward_segment_id.id |
    (if self.data.forward_segment_id.enabled { 0x80000000U } else { 0U }),
  )
  bytes.write_uint_le(
    self.data.reverse_segment_id.id |
    (if self.data.reverse_segment_id.enabled { 0x80000000U } else { 0U }),
  )
  bytes.write_uint_le(self.data.u)
  bytes.write_uint_le(self.data.v)
  bytes.write_uint_le(
    self.data.fwd_segment_position.to_uint() |
    (if self.data.is_startpoint { 0x8000U } else { 0U }),
  )
  bytes.to_bytes()
}

///|
pub impl @ds.RTreeEdgeData for ExtractorRTreeSegment with fn from_bytes(bytes) {
  if bytes.length() != 20 {
    raise @base.exception("invalid edge segment width")
  }
  let forward = bytes.unsafe_read_uint32_le(0)
  let backward = bytes.unsafe_read_uint32_le(4)
  let position = bytes.unsafe_read_uint32_le(16).to_uint16()
  {
    data: @model.EdgeBasedNodeSegment::{
      forward_segment_id: @base.SegmentID::new(
        forward & 0x7fffffffU,
        forward >> 31 == 1U,
      ),
      reverse_segment_id: @base.SegmentID::new(
        backward & 0x7fffffffU,
        backward >> 31 == 1U,
      ),
      u: bytes.unsafe_read_uint32_le(8),
      v: bytes.unsafe_read_uint32_le(12),
      fwd_segment_position: position & (0x7fff).to_uint16(),
      is_startpoint: (position & (0x8000).to_uint16()) != (0).to_uint16(),
    },
  }
}

///|
fn extractor_build_rtree(
  self : Extractor,
  node_segments : Array[@model.EdgeBasedNodeSegment],
  coordinates : Array[@geo.Coordinate],
) -> Unit raise {
  let startpoint_count = node_segments.fold(init=0, (count, segment) => {
    count + (if segment.is_startpoint { 1 } else { 0 })
  })
  if startpoint_count == 0 {
    raise @base.exception(
      "There are no snappable edges left after processing. Are you setting travel modes correctly in the profile? Cannot continue." +
      @base.source_ref("src/extractor/extractor.cpp", 1051),
    )
  }
  let rtree_segments = node_segments.map(data => ExtractorRTreeSegment::{
    data,
  })
  let coordinates_view = @base.VectorView::new(coordinates)
  let rtree = @ds.StaticRTree::build_file(
    rtree_segments[:],
    coordinates_view,
    self.config.get_path(".osrm.fileIndex"),
  )
  @model.write_ram_index(self.config.get_path(".osrm.ramIndex"), rtree)
}
