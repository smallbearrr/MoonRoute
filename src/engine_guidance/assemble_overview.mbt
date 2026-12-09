// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/assemble_overview.hpp, src/engine/guidance/assemble_overview.cpp

///|
fn calculate_overview_zoom_level(
  leg_geometries : ArrayView[LegGeometry],
) -> UInt32 {
  let mut south_west_lon = @geo.FixedLongitude(2147483647)
  let mut south_west_lat = @geo.FixedLatitude(2147483647)
  let mut north_east_lon = @geo.FixedLongitude(-2147483648)
  let mut north_east_lat = @geo.FixedLatitude(-2147483648)
  for geometry in leg_geometries {
    for coord in geometry.locations {
      if coord.lon < south_west_lon {
        south_west_lon = coord.lon
      }
      if coord.lat < south_west_lat {
        south_west_lat = coord.lat
      }
      if coord.lon > north_east_lon {
        north_east_lon = coord.lon
      }
      if coord.lat > north_east_lat {
        north_east_lat = coord.lat
      }
    }
  }
  @geo.get_fitted_zoom(
    @geo.Coordinate::new(south_west_lon, south_west_lat),
    @geo.Coordinate::new(north_east_lon, north_east_lat),
  )
}

///|
pub fn assembleOverview(
  leg_geometries : ArrayView[LegGeometry],
  use_simplification : Bool,
) -> Array[@geo.Coordinate] {
  let overview_geometry : Array[@geo.Coordinate] = []
  let mut leg_reverse_index = leg_geometries.length()
  let zoom_level = if use_simplification {
    let fitted = calculate_overview_zoom_level(leg_geometries)
    if fitted > 18U {
      18U
    } else {
      fitted
    }
  } else {
    0U
  }
  for geometry in leg_geometries {
    let locations = if use_simplification {
      @engine_types.douglasPeucker(geometry.locations[:], zoom_level)
    } else {
      geometry.locations
    }
    let end = if leg_reverse_index > 1 {
      leg_reverse_index = leg_reverse_index - 1
      locations.length() - 1
    } else {
      locations.length()
    }
    for i in 0..<end {
      overview_geometry.push(locations[i])
    }
  }
  overview_geometry
}
