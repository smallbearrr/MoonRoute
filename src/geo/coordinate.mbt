// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/coordinate.hpp, include/util/coordinate.hpp, src/util/coordinate.cpp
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
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
// ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
// ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
pub const COORDINATE_PRECISION : Double = 1_000_000.0

///|
#derive(Eq, Compare, Debug)
pub(all) struct FixedLatitude(Int32)

///|
#derive(Eq, Compare, Debug)
pub(all) struct FixedLongitude(Int32)

///|
#derive(Eq, Compare, Debug)
pub(all) struct FloatLatitude(Double)

///|
#derive(Eq, Compare, Debug)
pub(all) struct FloatLongitude(Double)

///|
#derive(Eq, Compare, Debug)
pub(all) struct UnsafeFloatLatitude(Double)

///|
#derive(Eq, Compare, Debug)
pub(all) struct UnsafeFloatLongitude(Double)

///|
fn round_fixed_coordinate(value : Double) -> Double {
  if value < 0.0 {
    -@math.floor(-value + 0.5)
  } else {
    @math.floor(value + 0.5)
  }
}

///|
pub fn to_fixed_latitude(value : FloatLatitude) -> FixedLatitude {
  FixedLatitude(round_fixed_coordinate(value.0 * COORDINATE_PRECISION).to_int())
}

///|
pub fn to_fixed_unsafe_latitude(
  value : UnsafeFloatLatitude,
) -> FixedLatitude raise @base.Exception {
  let rounded = round_fixed_coordinate(value.0 * COORDINATE_PRECISION)
  if rounded < -2147483648.0 || rounded > 2147483647.0 {
    raise @base.Exception::Exception(
      "latitude is outside fixed coordinate range",
    )
  }
  FixedLatitude(rounded.to_int())
}

///|
pub fn to_fixed_longitude(value : FloatLongitude) -> FixedLongitude {
  FixedLongitude(
    round_fixed_coordinate(value.0 * COORDINATE_PRECISION).to_int(),
  )
}

///|
pub fn to_fixed_unsafe_longitude(
  value : UnsafeFloatLongitude,
) -> FixedLongitude raise @base.Exception {
  let rounded = round_fixed_coordinate(value.0 * COORDINATE_PRECISION)
  if rounded < -2147483648.0 || rounded > 2147483647.0 {
    raise @base.Exception::Exception(
      "longitude is outside fixed coordinate range",
    )
  }
  FixedLongitude(rounded.to_int())
}

///|
pub fn to_floating_latitude(value : FixedLatitude) -> FloatLatitude {
  FloatLatitude(value.0.to_double() / COORDINATE_PRECISION)
}

///|
pub fn to_floating_longitude(value : FixedLongitude) -> FloatLongitude {
  FloatLongitude(value.0.to_double() / COORDINATE_PRECISION)
}

///|
#valtype
#derive(Eq, Debug)
pub(all) struct Coordinate {
  lon : FixedLongitude
  lat : FixedLatitude
}

///|
pub fn Coordinate::new(lon : FixedLongitude, lat : FixedLatitude) -> Coordinate {
  { lon, lat, }
}

///|
pub fn Coordinate::from_floating(
  lon : FloatLongitude,
  lat : FloatLatitude,
) -> Coordinate {
  { lon: to_fixed_longitude(lon), lat: to_fixed_latitude(lat), }
}

///|
pub fn Coordinate::from_unsafe(
  lon : UnsafeFloatLongitude,
  lat : UnsafeFloatLatitude,
) -> Coordinate raise @base.Exception {
  { lon: to_fixed_unsafe_longitude(lon), lat: to_fixed_unsafe_latitude(lat), }
}

///|
pub fn Coordinate::is_valid(self : Coordinate) -> Bool {
  self.lat.0 <= 90 * COORDINATE_PRECISION.to_int() &&
  self.lat.0 >= -90 * COORDINATE_PRECISION.to_int() &&
  self.lon.0 <= 180 * COORDINATE_PRECISION.to_int() &&
  self.lon.0 >= -180 * COORDINATE_PRECISION.to_int()
}

///|
#derive(Eq, Debug)
pub(all) struct FloatCoordinate {
  lon : FloatLongitude
  lat : FloatLatitude
}

///|
pub fn FloatCoordinate::new(
  lon : FloatLongitude,
  lat : FloatLatitude,
) -> FloatCoordinate {
  { lon, lat, }
}

///|
pub fn FloatCoordinate::from_fixed(
  lon : FixedLongitude,
  lat : FixedLatitude,
) -> FloatCoordinate {
  { lon: to_floating_longitude(lon), lat: to_floating_latitude(lat), }
}

///|
pub fn FloatCoordinate::from_coordinate(
  coordinate : Coordinate,
) -> FloatCoordinate {
  FloatCoordinate::from_fixed(coordinate.lon, coordinate.lat)
}

///|
pub fn FloatCoordinate::is_valid(self : FloatCoordinate) -> Bool {
  self.lat.0 <= 90.0 &&
  self.lat.0 >= -90.0 &&
  self.lon.0 <= 180.0 &&
  self.lon.0 >= -180.0
}

///|
pub fn Coordinate::from_float_coordinate(
  coordinate : FloatCoordinate,
) -> Coordinate {
  Coordinate::from_floating(coordinate.lon, coordinate.lat)
}
