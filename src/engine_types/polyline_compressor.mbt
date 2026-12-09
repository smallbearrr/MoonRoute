// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/polyline_compressor.hpp, src/engine/polyline_compressor.cpp

///|
pub type CoordVectorForwardIter = ArrayView[@geo.Coordinate]

///|
pub fn encode(number_to_encode : Int32, output : Ref[String]) -> Unit {
  let encoded = if number_to_encode < 0 {
    let absolute = 0U - number_to_encode.reinterpret_as_uint()
    (absolute << 1) - 1U
  } else {
    number_to_encode.reinterpret_as_uint() << 1
  }
  let mut value = encoded
  while value >= 0x20U {
    output.val = output.val +
      String::from_array([
        Char::from_int((0x20U | (value & 0x1fU)).reinterpret_as_int() + 63),
      ])
    value = value >> 5
  }
  output.val = output.val +
    String::from_array([Char::from_int(value.reinterpret_as_int() + 63)])
}

///|
pub fn decode_polyline_integer(
  polyline : String,
  position : Ref[Int32],
) -> Int32 {
  let mut result = 0U
  let mut shift = 0
  let mut value = 0x20
  while (value & 0x20) != 0 && shift < 31 && position.val < polyline.length() {
    value = polyline[position.val].to_int() - 63
    result = result | ((value.reinterpret_as_uint() & 0x1fU) << shift)
    position.val = position.val + 1
    shift = shift + 5
  }
  let decoded = if (result & 1U) == 1U {
    ((result >> 1) ^ 0xffffffffU).reinterpret_as_int()
  } else {
    (result >> 1).reinterpret_as_int()
  }
  decoded
}

///|
pub fn encodePolyline(
  geometry : ArrayView[@geo.Coordinate],
  precision~ : UInt32 = 100000U,
) -> String {
  if geometry.is_empty() {
    return ""
  }
  let coordinate_to_polyline = precision.to_double() / @geo.COORDINATE_PRECISION
  let output = Ref("")
  let mut previous_latitude = 0
  let mut previous_longitude = 0
  for coordinate in geometry {
    let latitude = (coordinate.lat.0.to_double() * coordinate_to_polyline)
      .round()
      .to_int()
    let longitude = (coordinate.lon.0.to_double() * coordinate_to_polyline)
      .round()
      .to_int()
    encode(latitude - previous_latitude, output)
    encode(longitude - previous_longitude, output)
    previous_latitude = latitude
    previous_longitude = longitude
  }
  output.val
}

///|
pub fn decodePolyline(
  polyline : String,
  precision~ : UInt32 = 100000U,
) -> Array[@geo.Coordinate] {
  let coordinates : Array[@geo.Coordinate] = []
  let coordinate_per_polyline = @geo.COORDINATE_PRECISION /
    precision.to_double()
  let position = Ref(0)
  let mut latitude = 0
  let mut longitude = 0
  while position.val < polyline.length() {
    latitude = latitude + decode_polyline_integer(polyline, position)
    longitude = longitude + decode_polyline_integer(polyline, position)
    coordinates.push(
      @geo.Coordinate::new(
        @geo.FixedLongitude(
          (longitude.to_double() * coordinate_per_polyline).to_int(),
        ),
        @geo.FixedLatitude(
          (latitude.to_double() * coordinate_per_polyline).to_int(),
        ),
      ),
    )
  }
  coordinates
}
