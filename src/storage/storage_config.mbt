// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/storage_config.hpp, src/storage/storage_config.cpp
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
/// Extracts the next whitespace-delimited feature dataset name, ignoring ASCII case.
pub fn parse_feature_dataset(
  input : @ref.Ref[String],
) -> @base.FeatureDataset raise @base.RuntimeError {
  let source = input.val
  let token = StringBuilder()
  let mut consumed = 0
  let mut reading_token = false
  for character in source {
    if !reading_token && character.is_ascii_whitespace() {
      consumed += character.utf16_len()
    } else if character.is_ascii_whitespace() {
      break
    } else {
      reading_token = true
      consumed += character.utf16_len()
      token.write_char(character.to_ascii_lowercase())
    }
  }
  input.val = source[consumed:].to_owned()
  let name = token.to_string()
  match name {
    "route_steps" => @base.ROUTE_STEPS
    "route_geometry" => @base.ROUTE_GEOMETRY
    _ =>
      raise @base.runtime_error(
        name,
        @base.UnknownFeatureDataset,
        "StorageConfig.parse_feature_dataset",
        None,
      )
  }
}

///|
/// Returns required file suffixes in lexicographic order.
pub fn get_required_files(
  disabled_feature_datasets : ArrayView[@base.FeatureDataset],
) -> Array[String] {
  let mut disable_steps = false
  let mut disable_geometry = false
  for dataset in disabled_feature_datasets {
    match dataset {
      @base.ROUTE_STEPS => disable_steps = true
      @base.ROUTE_GEOMETRY => disable_geometry = true
    }
  }
  let required = [
    ".osrm.datasource_names", ".osrm.ebg_nodes", ".osrm.edges", ".osrm.fileIndex",
    ".osrm.geometry", ".osrm.icd", ".osrm.maneuver_overrides", ".osrm.names", ".osrm.nbg_nodes",
    ".osrm.properties", ".osrm.ramIndex", ".osrm.timestamp", ".osrm.tld", ".osrm.tls",
    ".osrm.turn_duration_penalties", ".osrm.turn_weight_penalties",
  ]
  required.retain(fn(suffix) {
    match suffix {
      ".osrm.icd" | ".osrm.tld" | ".osrm.tls" =>
        !disable_steps && !disable_geometry
      ".osrm.edges" | ".osrm.names" => !disable_geometry
      _ => true
    }
  })
  required
}

///|
pub struct StorageConfig {
  pub io_config : @io.IOConfig
}

///|
pub fn StorageConfig::new(
  disabled_feature_datasets~ : ArrayView[@base.FeatureDataset] = [],
) -> StorageConfig {
  {
    io_config: @io.IOConfig::new(
      get_required_files(disabled_feature_datasets),
      [
        ".osrm.hsgr", ".osrm.cells", ".osrm.cell_metrics", ".osrm.mldgr", ".osrm.partition",
        ".osrm.openareas", ".osrm.openareas.ramIndex", ".osrm.openareas.fileIndex",
      ],
      [],
    ),
  }
}

///|
pub fn StorageConfig::from_path(
  base : String,
  disabled_feature_datasets~ : ArrayView[@base.FeatureDataset] = [],
) -> StorageConfig {
  let config = StorageConfig::new(disabled_feature_datasets~)
  config.io_config.use_default_output_names(base)
  config
}

///|
pub fn StorageConfig::get_path(
  self : StorageConfig,
  file_name : String,
) -> String raise {
  self.io_config.get_path(file_name)
}

///|
pub fn StorageConfig::is_required_configured_input(
  self : StorageConfig,
  file_name : String,
) -> Bool {
  self.io_config.is_required_configured_input(file_name)
}

///|
pub fn StorageConfig::list_input_files(self : StorageConfig) -> String {
  self.io_config.list_input_files()
}

///|
pub fn StorageConfig::list_input_files_with_seen(
  self : StorageConfig,
  seen : Map[String, Bool],
) -> String {
  self.io_config.list_input_files_with_seen(seen)
}

///|
pub fn StorageConfig::get_missing_files(
  self : StorageConfig,
) -> Array[String] raise {
  self.io_config.get_missing_files()
}

///|
pub fn StorageConfig::is_valid(self : StorageConfig) -> Bool raise {
  self.io_config.is_valid()
}
