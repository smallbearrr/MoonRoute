// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor_config.hpp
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
pub(all) struct ContractorConfig {
  mut base_path : String
  updater_config : @updater.UpdaterConfig
  mut output_path : String
  mut requested_num_threads : UInt32
}

///|
pub fn ContractorConfig::new() -> ContractorConfig {
  {
    base_path: "",
    updater_config: @updater.UpdaterConfig::new(),
    output_path: "",
    requested_num_threads: 0,
  }
}

///|
pub fn ContractorConfig::use_default_output_names(
  self : ContractorConfig,
  base : String,
) -> Unit {
  self.base_path = contractor_config_default_base_path(base)
  self.updater_config.use_default_output_names(base)
}

///|
fn contractor_config_default_base_path(base : String) -> String {
  for extension in [".osm.bz2", ".osm.pbf", ".osm.xml", ".pbf", ".osm", ".osrm"] {
    if base.find(extension) is Some(index) {
      return base[:index].to_owned() +
        base[index + extension.length():].to_owned()
    }
  }
  base
}

///|
fn contractor_config_is_configured(
  file_name : String,
  paths : Array[String],
) -> Bool {
  for path in paths {
    if path.has_suffix(file_name) {
      return true
    }
  }
  false
}

///|
fn contractor_config_required_files() -> Array[String] {
  [".osrm.ebg", ".osrm.ebg_nodes", ".osrm.properties"]
}

///|
fn contractor_config_output_files() -> Array[String] {
  [".osrm.hsgr", ".osrm.enw"]
}

///|
pub fn ContractorConfig::is_valid(self : ContractorConfig) -> Bool raise {
  let missing_files = self.get_missing_files()
  for path in missing_files {
    @base.Log::new(@base.LogWarning)
    .write("Missing/Broken File: " + path)
    .flush()
  }
  missing_files.is_empty() && self.updater_config.is_valid()
}

///|
pub fn ContractorConfig::get_path(
  self : ContractorConfig,
  extension : String,
) -> String raise {
  if !contractor_config_is_configured(
      extension,
      contractor_config_required_files(),
    ) &&
    !contractor_config_is_configured(extension, []) &&
    !contractor_config_is_configured(
      extension,
      contractor_config_output_files(),
    ) {
    raise @base.exception(
      "Tried to access file which is not configured: \{extension}",
    )
  }
  self.base_path + extension
}

///|
pub fn ContractorConfig::get_missing_files(
  self : ContractorConfig,
) -> Array[String] raise {
  let missing = []
  for file_name in contractor_config_required_files() {
    let path = self.base_path + file_name
    if !@sys.is_regular_file(path) {
      missing.push(path)
    }
  }
  missing
}

///|
pub fn ContractorConfig::is_required_configured_input(
  self : ContractorConfig,
  file_name : String,
) -> Bool {
  let _ = self
  contractor_config_is_configured(file_name, contractor_config_required_files())
}

///|
pub fn ContractorConfig::list_input_files(self : ContractorConfig) -> String {
  self.list_input_files_with_seen(Map([]))
}

///|
pub fn ContractorConfig::list_input_files_with_seen(
  self : ContractorConfig,
  seen : Map[String, Bool],
) -> String {
  let _ = self
  let output = StringBuilder()
  for path in contractor_config_required_files() {
    if path != "" && !seen.contains(path) {
      seen[path] = true
      output.write_string("required \{path}\n")
    }
  }
  output.to_string()
}

///|
pub fn ContractorConfig::get_output_path(
  self : ContractorConfig,
  extension : String,
) -> String raise {
  let path = self.get_path(extension)
  if self.output_path != "" {
    self.output_path + extension
  } else {
    path
  }
}
