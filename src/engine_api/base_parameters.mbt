// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/base_parameters.hpp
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
pub(all) enum SnappingType {
  Default
  Any
}

///|
#derive(Eq)
pub(all) enum OutputFormatType {
  JSON
  FLATBUFFERS
}

///|
#derive(Eq)
pub(all) struct BaseParameters {
  mut coordinates : Array[@geo.Coordinate]
  mut hints : Array[@engine_datafacade.Hint?]
  mut radiuses : Array[Double?]
  mut bearings : Array[@geo.Bearing?]
  mut approaches : Array[@geo.Approach?]
  mut exclude : Array[String]
  mut format : OutputFormatType?
  mut generate_hints : Bool
  mut skip_waypoints : Bool
  mut snapping : SnappingType
}

///|
pub fn BaseParameters::new(
  coordinates~ : Array[@geo.Coordinate] = [],
  hints~ : Array[@engine_datafacade.Hint?] = [],
  radiuses~ : Array[Double?] = [],
  bearings~ : Array[@geo.Bearing?] = [],
  approaches~ : Array[@geo.Approach?] = [],
  generate_hints~ : Bool = true,
  exclude~ : Array[String] = [],
  snapping~ : SnappingType = Default,
) -> BaseParameters {
  BaseParameters::{
    coordinates,
    hints,
    radiuses,
    bearings,
    approaches,
    exclude,
    format: Some(JSON),
    generate_hints,
    skip_waypoints: false,
    snapping,
  }.copy()
}

///|
fn BaseParameters::copy(self : BaseParameters) -> BaseParameters {
  {
    ..self,
    coordinates: self.coordinates.copy(),
    hints: self.hints.map(hint => {
      hint.map(value => {
        @engine_datafacade.Hint::new(segment_hints=value.segment_hints.copy())
      })
    }),
    radiuses: self.radiuses.copy(),
    bearings: self.bearings.copy(),
    approaches: self.approaches.copy(),
    exclude: self.exclude.copy(),
  }
}

///|
pub fn BaseParameters::is_valid(self : BaseParameters) -> Bool {
  let coordinate_count = self.coordinates.length()
  if self.hints.length() != 0 && self.hints.length() != coordinate_count {
    return false
  }
  if self.bearings.length() != 0 && self.bearings.length() != coordinate_count {
    return false
  }
  if self.radiuses.length() != 0 && self.radiuses.length() != coordinate_count {
    return false
  }
  if self.approaches.length() != 0 &&
    self.approaches.length() != coordinate_count {
    return false
  }
  for bearing in self.bearings {
    match bearing {
      Some(value) if !value.is_valid() => return false
      _ => ()
    }
  }
  true
}
