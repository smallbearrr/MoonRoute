// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/osrm.hpp, src/osrm/osrm.cpp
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
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
pub using @engine_api {type ResultT}

///|
pub using @base {type Status}

///|
pub using @engine_main {type EngineConfig}

///|
pub using @engine_api {
  type MatchParameters,
  type NearestParameters,
  type RouteParameters,
  type TableParameters,
  type TileParameters,
  type TripParameters,
}

///|
pub struct OSRM {
  priv engine : &@engine_main.EngineInterface
}

///|
pub fn OSRM::new(config : EngineConfig) -> OSRM raise {
  if !config.use_shared_memory && !config.storage_config.is_valid() {
    let missing = config.storage_config.get_missing_files().join(", ")
    raise @base.exception(
      "Required files are missing, cannot continue. Have all the pre-processing steps been run? Missing files: \{missing}",
    )
  }
  let engine = @engine_main.Engine::new(config)
  { engine, }
}

///|
fn json_result() -> @ref.Ref[ResultT] {
  let object : @json.Object = { values: Map([]), }
  @ref.Ref(ResultT::JsonObject(object))
}

///|
fn require_json(result : ResultT) -> @json.Object raise {
  match result {
    JsonObject(object) => object
    _ => raise @base.exception("Expected a JSON object result")
  }
}

///|
pub fn OSRM::route(
  self : OSRM,
  params : @engine_api.RouteParameters,
) -> (Status, @json.Object) raise {
  let result = json_result()
  let status = self.engine.route(params, result)
  (status, require_json(result.val))
}

///|
pub fn OSRM::route_with_status(
  self : OSRM,
  params : @engine_api.RouteParameters,
  result : @ref.Ref[ResultT],
) -> Status raise {
  self.engine.route(params, result)
}

///|
pub fn OSRM::table(
  self : OSRM,
  params : @engine_api.TableParameters,
) -> (Status, @json.Object) raise {
  let result = json_result()
  let status = self.engine.table(params, result)
  (status, require_json(result.val))
}

///|
pub fn OSRM::table_with_status(
  self : OSRM,
  params : @engine_api.TableParameters,
  result : @ref.Ref[ResultT],
) -> Status raise {
  self.engine.table(params, result)
}

///|
pub fn OSRM::nearest(
  self : OSRM,
  params : @engine_api.NearestParameters,
) -> (Status, @json.Object) raise {
  let result = json_result()
  let status = self.engine.nearest(params, result)
  (status, require_json(result.val))
}

///|
pub fn OSRM::nearest_with_status(
  self : OSRM,
  params : @engine_api.NearestParameters,
  result : @ref.Ref[ResultT],
) -> Status raise {
  self.engine.nearest(params, result)
}

///|
pub fn OSRM::trip(
  self : OSRM,
  params : @engine_api.TripParameters,
) -> (Status, @json.Object) raise {
  let result = json_result()
  let status = self.engine.trip(params, result)
  (status, require_json(result.val))
}

///|
pub fn OSRM::trip_with_status(
  self : OSRM,
  params : @engine_api.TripParameters,
  result : @ref.Ref[ResultT],
) -> Status raise {
  self.engine.trip(params, result)
}

///|
pub fn OSRM::match_request(
  self : OSRM,
  params : @engine_api.MatchParameters,
) -> (Status, @json.Object) raise {
  let result = json_result()
  let status = self.engine.matching(params, result)
  (status, require_json(result.val))
}

///|
pub fn OSRM::match_with_status(
  self : OSRM,
  params : @engine_api.MatchParameters,
  result : @ref.Ref[ResultT],
) -> Status raise {
  self.engine.matching(params, result)
}

///|
pub fn OSRM::tile(
  self : OSRM,
  params : @engine_api.TileParameters,
) -> (Status, Bytes) raise {
  let result = @ref.Ref(ResultT::String(b""))
  let status = self.engine.tile(params, result)
  match result.val {
    String(bytes) => (status, bytes)
    _ => raise @base.exception("Expected a vector tile result")
  }
}

///|
pub fn OSRM::tile_with_status(
  self : OSRM,
  params : @engine_api.TileParameters,
  result : @ref.Ref[ResultT],
) -> Status raise {
  self.engine.tile(params, result)
}

///|
pub fn OSRM::close(self : OSRM) -> Unit raise {
  self.engine.close()
}
