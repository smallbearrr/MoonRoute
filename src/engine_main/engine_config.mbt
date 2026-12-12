// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/engine_config.hpp, src/engine/engine_config.cpp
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
pub(all) enum Algorithm {
  CH
  MLD
}

///|
pub(all) struct EngineConfig {
  pub mut storage_config : @storage.StorageConfig
  pub mut max_locations_trip : Int32
  pub mut max_locations_viaroute : Int32
  pub mut max_locations_distance_table : Int32
  pub mut max_locations_map_matching : Int32
  pub mut max_locations_nearest : Int32
  pub mut max_radius_map_matching : Double
  pub mut max_results_nearest : Int32
  pub mut default_radius : Double
  pub mut max_alternatives : Int32
  pub mut use_shared_memory : Bool
  pub mut memory_file : String
  pub mut use_mmap : Bool
  pub mut algorithm : Algorithm
  pub mut disable_feature_dataset : Array[@base.FeatureDataset]
  pub mut verbosity : String
  pub mut dataset_name : String
}

///|
pub fn EngineConfig::new() -> EngineConfig {
  {
    storage_config: @storage.StorageConfig::new(),
    max_locations_trip: -1,
    max_locations_viaroute: -1,
    max_locations_distance_table: -1,
    max_locations_map_matching: -1,
    max_locations_nearest: 10,
    max_radius_map_matching: -1.0,
    max_results_nearest: -1,
    default_radius: -1.0,
    max_alternatives: 3,
    use_shared_memory: true,
    memory_file: "",
    use_mmap: true,
    algorithm: CH,
    disable_feature_dataset: [],
    verbosity: "",
    dataset_name: "",
  }
}

///|
pub fn EngineConfig::is_valid(self : EngineConfig) -> Bool raise {
  let all_path_are_empty = self.storage_config.get_path("") == ""
  let limits_valid = (
      self.max_locations_distance_table == -1 ||
      self.max_locations_distance_table > 2
    ) &&
    (
      self.max_locations_map_matching == -1 ||
      self.max_locations_map_matching > 2
    ) &&
    (self.max_radius_map_matching == -1.0 || self.max_radius_map_matching > 0.0) &&
    (self.max_locations_trip == -1 || self.max_locations_trip > 2) &&
    (self.max_locations_viaroute == -1 || self.max_locations_viaroute > 2) &&
    (self.max_results_nearest == -1 || self.max_results_nearest > 0) &&
    (self.max_locations_nearest == -1 || self.max_locations_nearest > 0) &&
    (self.default_radius == -1.0 || self.default_radius > 0.0) &&
    self.max_alternatives >= 0
  (
    (self.use_shared_memory && all_path_are_empty) ||
    (self.use_mmap && self.storage_config.is_valid()) ||
    self.storage_config.is_valid()
  ) &&
  limits_valid
}
