// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/to_osm_link.hpp

///|
test "to_osm_link_float_formats_ten_significant_digits" {
  let coordinate = FloatCoordinate::new(
    FloatLongitude(12.34567890123),
    FloatLatitude(45.12345678901),
  )
  assert_eq(
    to_osm_link_float(coordinate),
    "http://www.openstreetmap.org/?zoom=18&mlat=45.12345679&mlon=12.3456789",
  )
}
