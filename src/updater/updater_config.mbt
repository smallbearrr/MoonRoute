// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/updater/updater_config.hpp
// Original copyright notice retained below.
//
// Copyright (c) 2017, Project OSRM contributors
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met.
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
pub(all) struct UpdaterConfig {
  mut io_config : @io.IOConfig
  mut base_path : String
  mut log_edge_updates_factor : Double
  mut valid_now : Int64
  mut segment_speed_lookup_paths : Array[String]
  mut turn_penalty_lookup_paths : Array[String]
  mut tz_file_path : String
}

///|
pub fn UpdaterConfig::as_io_config(self : UpdaterConfig) -> @io.IOConfig {
  self.io_config.use_default_output_names(self.base_path)
  self.io_config
}

///|
pub fn UpdaterConfig::new() -> UpdaterConfig {
  {
    io_config: @io.IOConfig::new(
      [
        ".osrm.ebg", ".osrm.turn_weight_penalties", ".osrm.turn_duration_penalties",
        ".osrm.turn_penalties_index", ".osrm.nbg_nodes", ".osrm.ebg_nodes", ".osrm.geometry",
        ".osrm.fileIndex", ".osrm.properties", ".osrm.restrictions", ".osrm.enw",
      ],
      [],
      [".osrm.datasource_names"],
    ),
    base_path: "",
    log_edge_updates_factor: 0.0,
    valid_now: 0,
    segment_speed_lookup_paths: [],
    turn_penalty_lookup_paths: [],
    tz_file_path: "",
  }
}

///|
pub fn UpdaterConfig::use_default_output_names(
  self : UpdaterConfig,
  base : String,
) -> Unit {
  self.io_config.use_default_output_names(base)
  self.base_path = self.io_config.base_path
}

///|
pub fn UpdaterConfig::get_path(
  self : UpdaterConfig,
  file_name : String,
) -> String raise {
  let _ = self.as_io_config().get_path(file_name)
  self.base_path + file_name
}

///|
pub fn UpdaterConfig::is_valid(self : UpdaterConfig) -> Bool raise {
  let missing_files = self.get_missing_files()
  for path in missing_files {
    @base.Log::new(@base.LogWarning)
    .write("Missing/Broken File: " + path)
    .flush()
  }
  missing_files.is_empty()
}

///|
pub fn UpdaterConfig::get_missing_files(
  self : UpdaterConfig,
) -> Array[String] raise {
  let missing_files = []
  for
    file_name in [
      ".osrm.ebg", ".osrm.turn_weight_penalties", ".osrm.turn_duration_penalties",
      ".osrm.turn_penalties_index", ".osrm.nbg_nodes", ".osrm.ebg_nodes", ".osrm.geometry",
      ".osrm.fileIndex", ".osrm.properties", ".osrm.restrictions", ".osrm.enw",
    ] {
    let path = self.base_path + file_name
    if !@sys.is_regular_file(path) {
      missing_files.push(path)
    }
  }
  missing_files
}

///|
pub fn UpdaterConfig::is_required_configured_input(
  self : UpdaterConfig,
  file_name : String,
) -> Bool {
  self.as_io_config().is_required_configured_input(file_name)
}

///|
pub fn UpdaterConfig::list_input_files(self : UpdaterConfig) -> String {
  self.as_io_config().list_input_files()
}

///|
pub fn UpdaterConfig::list_input_files_with_seen(
  self : UpdaterConfig,
  seen : Map[String, Bool],
) -> String {
  self.as_io_config().list_input_files_with_seen(seen)
}
