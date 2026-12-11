// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/match_parameters.hpp
// Original copyright notice retained below.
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
#derive(Eq)
pub(all) enum GapsType {
  Split
  Ignore
}

///|
#derive(Eq)
pub(all) struct MatchParameters {
  route : RouteParameters
  mut timestamps : Array[UInt32]
  mut gaps : GapsType
  mut tidy : Bool
}

///|
pub fn MatchParameters::new(
  route~ : RouteParameters = RouteParameters::new(),
  timestamps~ : Array[UInt32] = [],
  gaps~ : GapsType = Split,
  tidy~ : Bool = false,
) -> MatchParameters {
  {
    route: {
      ..route,
      base: route.base.copy(),
      waypoints: route.waypoints.copy(),
    },
    timestamps: timestamps.copy(),
    gaps,
    tidy,
  }
}

///|
pub fn MatchParameters::is_valid(self : MatchParameters) -> Bool {
  self.route.is_valid() &&
  (
    self.timestamps.is_empty() ||
    self.timestamps.length() == self.route.base.coordinates.length()
  )
}
