// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extractor_config.hpp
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
pub(all) struct ExtractorConfig {
  io_config : @io.IOConfig
  mut input_path : String
  mut profile_path : String
  mut location_dependent_data_paths : Array[String]
  mut output_path : String
  mut data_version : String
  mut requested_num_threads : UInt32
  mut small_component_size : UInt32
  mut use_metadata : Bool
  mut parse_conditionals : Bool
  mut use_locations_cache : Bool
  mut dump_nbg_graph : Bool
  mut driving_side_index : String
}

///|
pub fn ExtractorConfig::new() -> ExtractorConfig {
  {
    io_config: @io.IOConfig::new([""], [], [
      ".osrm.nbg", ".osrm.restrictions", ".osrm.names", ".osrm.tls", ".osrm.tld",
      ".osrm.geometry", ".osrm.nbg_nodes", ".osrm.ebg_nodes", ".osrm.timestamp",
      ".osrm.edges", ".osrm.ebg", ".osrm.ramIndex", ".osrm.fileIndex", ".osrm.turn_duration_penalties",
      ".osrm.turn_weight_penalties", ".osrm.turn_penalties_index", ".osrm.enw", ".osrm.properties",
      ".osrm.icd", ".osrm.cnbg", ".osrm.cnbg_to_ebg", ".osrm.maneuver_overrides",
      ".osrm.openareas", ".osrm.openareas.ramIndex", ".osrm.openareas.fileIndex",
    ]),
    input_path: "",
    profile_path: "",
    location_dependent_data_paths: [],
    output_path: "",
    data_version: "",
    requested_num_threads: 0,
    small_component_size: 1000,
    use_metadata: false,
    parse_conditionals: false,
    use_locations_cache: true,
    dump_nbg_graph: false,
    driving_side_index: "on",
  }
}

///|
fn ExtractorConfig::workers(self : ExtractorConfig) -> UInt32 {
  if self.requested_num_threads == 0U {
    @sys.hardware_concurrency()
  } else {
    self.requested_num_threads
  }
}

///|
pub fn ExtractorConfig::use_default_output_names(
  self : ExtractorConfig,
  base : String,
) -> Unit {
  self.io_config.use_default_output_names(base)
}

///|
pub fn ExtractorConfig::get_path(
  self : ExtractorConfig,
  file_name : String,
) -> String raise {
  self.io_config.get_path(file_name)
}

///|
pub fn ExtractorConfig::is_required_configured_input(
  self : ExtractorConfig,
  file_name : String,
) -> Bool {
  self.io_config.is_required_configured_input(file_name)
}

///|
pub fn ExtractorConfig::list_input_files(self : ExtractorConfig) -> String {
  self.io_config.list_input_files()
}

///|
pub fn ExtractorConfig::list_input_files_with_seen(
  self : ExtractorConfig,
  seen : Map[String, Bool],
) -> String {
  self.io_config.list_input_files_with_seen(seen)
}

///|
pub fn ExtractorConfig::get_missing_files(
  self : ExtractorConfig,
) -> Array[String] raise {
  self.io_config.get_missing_files()
}

///|
pub fn ExtractorConfig::is_valid(self : ExtractorConfig) -> Bool raise {
  self.io_config.is_valid()
}
