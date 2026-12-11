// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/header_size.hpp
// Original copyright notice retained below.
//
// Copyright (c) 2026, Project OSRM contributors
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
pub fn deriveMaxHeaderSize(config : @engine_main.EngineConfig) -> UInt32 {
  let max_coordinates = max_coordinates(config)
  let estimated_size = 48U * max_coordinates.reinterpret_as_uint() + 1024U
  (8U * 1024U).max(estimated_size)
}

///|
pub fn deriveMaxBodySize(config : @engine_main.EngineConfig) -> UInt64 {
  let max_coordinates = max_coordinates(config)
  if max_coordinates <= 0 {
    1024UL * 1024UL
  } else {
    (1024UL * 1024UL).max(128UL * max_coordinates.to_uint64() + 4096UL)
  }
}

///|
fn max_coordinates(config : @engine_main.EngineConfig) -> Int32 {
  let max_location_limit = config.max_locations_trip.max(
    config.max_locations_viaroute.max(
      config.max_locations_distance_table.max(config.max_locations_map_matching),
    ),
  )
  if max_location_limit < 0 {
    0
  } else {
    max_location_limit
  }
}
