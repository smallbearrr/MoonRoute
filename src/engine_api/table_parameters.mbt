// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/table_parameters.hpp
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
pub(all) enum FallbackCoordinateType {
  Input
  Snapped
}

///|
#derive(Eq)
pub(all) enum TableAnnotationsType {
  None
  Duration
  Distance
  All
}

///|
fn TableAnnotationsType::bits(self : TableAnnotationsType) -> UInt32 {
  match self {
    None => 0x00
    Duration => 0x01
    Distance => 0x02
    All => 0x03
  }
}

///|
/// Checks whether the sets have any annotation in common.
pub fn TableAnnotationsType::intersects(
  self : TableAnnotationsType,
  other : TableAnnotationsType,
) -> Bool {
  (self.bits() & other.bits()) != 0U
}

///|
pub impl BitOr for TableAnnotationsType with fn lor(self, other) {
  match self.bits() | other.bits() {
    0x00 => None
    0x01 => Duration
    0x02 => Distance
    _ => All
  }
}

///|
#derive(Eq)
pub(all) struct TableParameters {
  base : BaseParameters
  mut sources : Array[Int32]
  mut destinations : Array[Int32]
  mut fallback_speed : Double
  mut fallback_coordinate_type : FallbackCoordinateType
  mut annotations : TableAnnotationsType
  mut scale_factor : Double
}

///|
pub fn TableParameters::new(
  base~ : BaseParameters = BaseParameters::new(),
  sources~ : Array[Int32] = [],
  destinations~ : Array[Int32] = [],
  annotations~ : TableAnnotationsType = Duration,
  fallback_speed~ : Double = @base.from_alias(@base.invalid_fallback_speed).to_double(),
  fallback_coordinate_type~ : FallbackCoordinateType = Input,
  scale_factor~ : Double = 1.0,
) -> TableParameters {
  {
    base: base.copy(),
    sources: sources.copy(),
    destinations: destinations.copy(),
    fallback_speed,
    fallback_coordinate_type,
    annotations,
    scale_factor,
  }
}

///|
pub fn TableParameters::is_valid(self : TableParameters) -> Bool {
  if !self.base.is_valid() {
    return false
  }
  let coordinate_count = self.base.coordinates.length()
  if coordinate_count < 2 {
    return false
  }
  let out_of_range = index => index < 0 || index >= coordinate_count
  if self.sources.any(out_of_range) {
    return false
  }
  if self.destinations.any(out_of_range) {
    return false
  }
  if self.fallback_speed <= 0.0 {
    return false
  }
  if self.scale_factor <= 0.0 {
    return false
  }
  true
}
