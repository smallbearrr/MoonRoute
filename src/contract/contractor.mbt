// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor.hpp, src/contractor/contractor.cpp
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
//

///|
pub struct Contractor {
  priv config : ContractorConfig
}

///|
/// Creates a contractor using a snapshot of the supplied configuration.
pub fn Contractor::new(config : ContractorConfig) -> Contractor {
  let updater_config = config.updater_config
  let io_config = updater_config.io_config
  // The updater derives the I/O base path from its own base_path.
  let io_snapshot = @io.IOConfig::new(
    io_config.required_input_files,
    io_config.optional_input_files,
    io_config.output_files,
  )
  let updater_config = {
    ..updater_config,
    io_config: io_snapshot,
    segment_speed_lookup_paths: updater_config.segment_speed_lookup_paths.copy(),
    turn_penalty_lookup_paths: updater_config.turn_penalty_lookup_paths.copy(),
  }
  { config: { ..config, updater_config, }, }
}

///|
impl ContractorInputEdge for @model.EdgeBasedEdge with fn as_contractor_edge(
  self,
) {
  let { source, target, data, } = self
  {
    source,
    target,
    data: ContractorEdgeData::new(
      data.weight,
      data.duration,
      data.distance,
      1,
      data.turn_id,
      false,
      data.forward,
      data.backward,
    ),
  }
}

///|
/// Contracts the edge-expanded graph and writes the configured hierarchy file.
pub fn Contractor::run(self : Contractor) -> Int32 raise {
  let config = self.config
  let preparing = @bench.monotonic_clock_start()
  let timings = ContractTimings::new()
  timings.label = "preprocessing"
  let cpu_start = if timings.enabled {
    @sys.spmd_cpu_time_microseconds()
  } else {
    None
  }

  contractor_log("Reading node weights.")
  let node_weights = @model.read_edge_based_node_weights(
    config.get_path(".osrm.enw"),
  )
  contractor_log("Done reading node weights.")

  contractor_log("Loading edge-expanded graph representation")
  let edges = []
  let updater = @updater.Updater::new(config.updater_config)
  let connectivity_checksum = @ref.Ref(0U)
  let node_count = updater.load_and_update_edge_expanded_graph(
    edges, node_weights, connectivity_checksum,
  )

  let contraction = @bench.monotonic_clock_start()
  let (metric_name, node_filters) = {
    let node_data = @model.read_node_data(config.get_path(".osrm.ebg_nodes"))
    let properties = @model.read_profile_properties_file(
      config.get_path(".osrm.properties"),
    )
    let metric_name = properties.get_weight_name()
    let node_filters = @model.exclude_flags_to_node_filter(
      node_count, node_data, properties,
    )
    (metric_name, node_filters)
  }
  let requested = if config.requested_num_threads == 0U {
    @sys.hardware_concurrency()
  } else {
    config.requested_num_threads
  }
  timings.mark("read_update_filters")
  let input = to_contractor_graph(node_count, edges[:])
  timings.mark("build")
  timings.begin()
  let (graph, filters) = contract_excludable_graph(
    input,
    node_filters,
    workers=requested.min(2147483647U).reinterpret_as_int().max(1),
  )
  timings.mark("contract")
  let contraction_seconds = @bench.monotonic_clock_end(contraction) /
    1_000_000.0
  contractor_log("Contracted graph has \{graph.get_number_of_edges()} edges.")
  contractor_log("Contraction took \{contraction_seconds} sec")

  timings.begin()
  let edge_filter = @base.Vector::new(
    data=filters.map(filter => @base.Vector::new(data=filter)),
  )
  let metrics : Map[String, @ch_data.ContractedMetric] = Map([
    (metric_name, { graph, edge_filter, }),
  ])
  @ch_data.write_graph(
    config.get_output_path(".osrm.hsgr"),
    metrics,
    connectivity_checksum.val,
  )

  timings.mark("write_hsgr")
  timings.report()
  let preparing_seconds = @bench.monotonic_clock_end(preparing) / 1_000_000.0
  if timings.enabled {
    let cpu_us = cpu_start.bind(start => {
      @sys.spmd_cpu_time_microseconds().map(end => end - start)
    })
    let rss = @sys.peak_resident_memory_bytes()
    @base.Log::new(LogDebug)
    .write(
      "contract total workers=\{requested} wall_s=\{preparing_seconds} cpu_us=\{cpu_us} owner_peak_rss_bytes=\{rss}",
    )
    .flush()
  }
  contractor_log("Preprocessing : \{preparing_seconds} seconds")
  contractor_log("finished preprocessing")
  0
}

///|
fn contractor_log(message : String) -> Unit {
  @base.Log::new(@base.LogInfo).write(message).flush()
}
