// MoonRoute infrastructure, no OSRM source.

///|
priv struct DrivingSideRegion {
  polygon : @geometry.Polygon[@geometry.Point]
  bounds : @geometry.Box
}

///|
priv struct DrivingSideClassifier {
  regions : Array[DrivingSideRegion]
}

///|
pub fn new_driving_side_index(
  mode : @extractor_main.Mode,
) -> @extractor_main.DrivingSideIndex raise {
  let classifier : &@extractor_main.Index? = match mode {
    @extractor_main.Off => None
    @extractor_main.Auto | @extractor_main.Always =>
      Some(DrivingSideClassifier::from_geojson(driving_side_geojson))
  }
  @extractor_main.DrivingSideIndex::new(mode, classifier~)
}

///|
fn DrivingSideClassifier::from_geojson(source : String) -> Self raise {
  guard @json.parse(source) is { "features": Array(features), .. } else {
    raise @base.exception("Driving side data must contain a feature collection")
  }
  let regions = features.map(feature => {
    guard feature
      is {
        "properties": { "driving_side": String("left"), .. },
        "geometry": {
          "type": String("Polygon"),
          "coordinates": Array(rings),
          ..
        },
        ..
      } &&
      rings is [outer, .. inners] else {
      raise @base.exception(
        "Driving side feature must contain a left-hand polygon",
      )
    }
    let outer = read_driving_side_ring(outer)
    {
      bounds: @geometry.envelope(outer),
      polygon: { outer, inners: inners.map(read_driving_side_ring), },
    }
  })
  { regions, }
}

///|
fn read_driving_side_ring(ring : Json) -> Array[@geometry.Point] raise {
  guard ring is Array(coordinates) && coordinates.length() >= 4 else {
    raise @base.exception("Driving side polygon must contain closed rings")
  }
  let points = coordinates.map(coordinate => {
    guard coordinate is Array([Number(x), Number(y)]) else {
      raise @base.exception("Invalid driving side coordinate")
    }
    @geometry.Point::{ x, y, }
  })
  guard points[0] == points[points.length() - 1] else {
    raise @base.exception("Driving side polygon must contain closed rings")
  }
  points
}

///|
impl @extractor_main.Index for DrivingSideClassifier with fn classify_point(
  self,
  lat,
  lon,
) {
  let point : @geometry.Point = { x: lon, y: lat, }
  for region in self.regions {
    if region.bounds.covers(point) &&
      @geometry.within_polygon(Cartesian, point, region.polygon) {
      return { available: true, classification: Yes, }
    }
  }
  { available: true, classification: No, }
}

///|
impl @extractor_main.Index for DrivingSideClassifier with fn classify_bbox(
  self,
  min_lat,
  min_lon,
  max_lat,
  max_lon,
) {
  let corner : @geometry.Point = { x: min_lon, y: min_lat, }
  let extent = @geometry.Box::new(corner, { x: max_lon, y: max_lat, })
  let mut boundary_in_extent = false
  for region in self.regions {
    if !region.bounds.intersects(extent) {
      continue
    }
    let polygon = region.polygon
    // A boundary can enter the extent even when all corners have the same side.
    if !@geometry.clip_linestring(extent, polygon.outer).is_empty() ||
      polygon.inners.any(ring => {
        !@geometry.clip_linestring(extent, ring).is_empty()
      }) {
      boundary_in_extent = true
    } else if @geometry.within_polygon(Cartesian, corner, polygon) {
      return { available: true, classification: Yes, }
    }
  }
  {
    available: true,
    classification: if boundary_in_extent {
      Partially
    } else {
      No
    },
  }
}
