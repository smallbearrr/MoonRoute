// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/extractor.hpp, src/osrm/extractor.cpp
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
pub fn extract(config : ExtractorConfig) -> Unit raise {
  let driving_side_mode = @extractor_main.parse_mode(config.driving_side_index).unwrap_or(
    @extractor_main.Off,
  )
  let extractor = @extractor_main.Extractor::new(config)
  let native_selection = match
    @env.get_env_var("MOONROUTE_NATIVE_CAR_PROFILE") {
    Some("1") => 1
    None => 2
    _ => 0
  }
  let native_requested = native_selection != 0
  if use_native_car(native_requested, config, driving_side_mode) {
    @base.Log::new(@base.LogInfo)
    .write("Using native standard car profile")
    .flush()
    let driving_side_index = @lua_runtime.new_driving_side_index(
      driving_side_mode,
    )
    let environment = @native_profile.NativeCarEnvironment::new(
      driving_side_index~,
    )
    ignore(
      extractor.run_with_pbf_fused_profile(environment, () => {
        Some(environment.block_profile())
      }),
    )
  } else {
    if native_selection == 1 {
      @base.Log::new(@base.LogInfo)
      .write("Native standard car profile unavailable, using Lua profile")
      .flush()
    }
    let environment = @lua_runtime.Sol2ScriptingEnvironment::new(
      config.profile_path,
      config.location_dependent_data_paths,
      driving_side_mode~,
    )
    ignore(
      extractor.run_with_block_profile(environment, () => {
        environment.block_profile()
      }),
    )
  }
}
