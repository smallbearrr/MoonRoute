// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/route_parameters.hpp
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
pub(all) enum GeometriesType {
  Polyline
  Polyline6
  GeoJSON
}

///|
#derive(Eq)
pub(all) enum OverviewType {
  Simplified
  Full
  False
  ByLegs
}

///|
pub(all) enum RouteAnnotationsType {
  None
  Duration
  Nodes
  Distance
  Weight
  Datasources
  Speed
  All
  Combined(UInt32)
}

///|
fn RouteAnnotationsType::bits(self : RouteAnnotationsType) -> UInt32 {
  match self {
    None => 0x00
    Duration => 0x01
    Nodes => 0x02
    Distance => 0x04
    Weight => 0x08
    Datasources => 0x10
    Speed => 0x20
    All => 0x3f
    Combined(bits) => bits
  }
}

///|
pub impl Eq for RouteAnnotationsType with fn equal(self, other) {
  self.bits() == other.bits()
}

///|
/// Checks whether the sets have any annotation in common.
pub fn RouteAnnotationsType::intersects(
  self : RouteAnnotationsType,
  other : RouteAnnotationsType,
) -> Bool {
  (self.bits() & other.bits()) != 0U
}

///|
pub impl BitOr for RouteAnnotationsType with fn lor(self, other) {
  match self.bits() | other.bits() {
    0x00 => None
    0x01 => Duration
    0x02 => Nodes
    0x04 => Distance
    0x08 => Weight
    0x10 => Datasources
    0x20 => Speed
    0x3f => All
    bits => Combined(bits)
  }
}

///|
#derive(Eq)
pub(all) struct RouteParameters {
  base : BaseParameters
  mut steps : Bool
  mut alternatives : Bool
  mut number_of_alternatives : UInt32
  mut annotations : Bool
  mut annotations_type : RouteAnnotationsType
  mut geometries : GeometriesType
  mut overview : OverviewType
  mut continue_straight : Bool?
  mut waypoints : Array[Int32]
}

///|
/// An explicit annotation mask takes precedence over the boolean setting.
pub fn RouteParameters::new(
  base~ : BaseParameters = BaseParameters::new(),
  steps~ : Bool = false,
  alternatives~ : Bool = false,
  annotations~ : Bool = false,
  annotations_type? : RouteAnnotationsType,
  geometries~ : GeometriesType = Polyline,
  overview~ : OverviewType = Simplified,
  continue_straight? : Bool,
  waypoints~ : Array[Int32] = [],
) -> RouteParameters {
  let annotations_type = annotations_type.unwrap_or(
    if annotations {
      RouteAnnotationsType::All
    } else {
      RouteAnnotationsType::None
    },
  )
  {
    base: base.copy(),
    steps,
    alternatives,
    number_of_alternatives: if alternatives {
      1U
    } else {
      0U
    },
    annotations: annotations_type != RouteAnnotationsType::None,
    annotations_type,
    geometries,
    overview,
    continue_straight,
    waypoints: waypoints.copy(),
  }
}

///|
pub fn RouteParameters::is_valid(self : RouteParameters) -> Bool {
  let coordinate_count = self.base.coordinates.length()
  let coordinates_ok = coordinate_count >= 2
  let base_params_ok = self.base.is_valid()
  let valid_waypoints = self.waypoints.all(w => w >= 0 && w < coordinate_count)
  coordinates_ok && base_params_ok && valid_waypoints
}
