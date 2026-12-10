// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/timezones.hpp, src/util/timezones.cpp

///|
pub type PointT = @geometry.Point

///|
pub type PolygonT = @geometry.Polygon[PointT]

///|
pub type BoxT = @geometry.Box

///|
pub type RTreeT = @geometry.RTree[Int32]

///|
pub type LocalTimeT = (PolygonT, @sys.LocalTime)

///|
pub struct Timezoner {
  priv index : RTreeT
  priv local_times : Array[LocalTimeT]
}

///|
pub fn Timezoner::new() -> Timezoner {
  { index: @geometry.RTree::build([]), local_times: [], }
}

///|
pub fn Timezoner::from_geojson(
  source : String,
  utc_seconds : Int64,
) -> Timezoner raise @base.Exception {
  let document = @json.parse(source) catch {
    _ => raise @base.exception("Failed to parse timezone geojson")
  }
  Timezoner::from_document(document, utc_seconds)
}

///|
pub fn Timezoner::from_file(
  filename : String,
  utc_seconds : Int64,
) -> Timezoner raise @base.Exception {
  if filename == "" {
    raise @base.exception("Missing time zone geojson file")
  }
  let descriptor = @sys.fileio_open(filename, false, false, false, false, false) catch {
    _ => raise @base.exception("failed to open \{filename}")
  }
  let contents : Array[Byte] = []
  let buffer = Bytes::make(4096, 0)
  try {
    for ;; {
      let count = @sys.fileio_read(descriptor, buffer, 4096)
      if count == 0 {
        break
      }
      for i in 0..<count.to_int() {
        contents.push(buffer[i])
      }
    }
    @sys.fileio_close(descriptor)
  } catch {
    _ => {
      @sys.fileio_close(descriptor) catch {
        _ => ()
      }
      raise @base.exception("failed to read \{filename}")
    }
  }
  let source = @utf8.decode_lossy(Bytes::from_array(contents[:]))
  Timezoner::from_geojson(source, utc_seconds)
}

///|
fn Timezoner::from_document(
  document : Json,
  utc_seconds : Int64,
) -> Timezoner raise @base.Exception {
  guard document is Object(root) else {
    raise @base.exception(
      "Failed to parse time zone file. Missing type member.",
    )
  }
  match root.get("type") {
    Some(String(kind)) if kind == "FeatureCollection" => ()
    Some(String(_)) =>
      raise @base.exception(
        "Failed to parse time zone file. Geojson is not of FeatureCollection type",
      )
    Some(_) =>
      raise @base.exception(
        "Failed to parse time zone file. Missing string-based type member.",
      )
    None =>
      raise @base.exception(
        "Failed to parse time zone file. Missing type member.",
      )
  }
  let features = match root.get("features") {
    Some(Array(values)) => values
    _ =>
      raise @base.exception(
        "Failed to parse time zone file. Missing features list.",
      )
  }
  let local_times : Array[(@geometry.Polygon[@geometry.Point], @sys.LocalTime)] = []
  let entries : Array[(@geometry.Box, Int32)] = []
  for feature in features {
    validate_feature(feature)
    let feature_members = match feature {
      Object(members) => members
      _ => raise @base.exception("Feature is missing type member.")
    }
    let properties = match feature_members.get("properties") {
      Some(Object(members)) => members
      _ => raise @base.exception("Feature is missing properties member.")
    }
    let timezone = match properties.get("tzid") {
      Some(String(value)) => value
      Some(_) => raise @base.exception("Feature has non-string 'tzid' value.")
      None =>
        match properties.get("TZID") {
          Some(String(value)) => value
          Some(_) =>
            raise @base.exception("Feature has non-string 'TZID' value.")
          None =>
            raise @base.exception(
              "Feature is missing 'tzid' member in properties.",
            )
        }
    }
    let geometry = match feature_members.get("geometry") {
      Some(Object(value)) => value
      _ => raise @base.exception("Feature non-object geometry member.")
    }
    match geometry.get("type") {
      Some(String(kind)) if kind == "Polygon" => {
        let coordinates = match geometry.get("coordinates") {
          Some(Array(value)) => value
          _ =>
            raise @base.exception(
              "Feature geometry has a non-array coordinates member.",
            )
        }
        let outer = match coordinates[0] {
          Array(ring) => ring
          _ => raise @base.exception("Polygon geometry missing outer ring")
        }
        let points : Array[@geometry.Point] = []
        for coordinate in outer {
          validate_coordinate(coordinate)
          let values = match coordinate {
            Array(value) => value
            _ =>
              raise @base.exception(
                "Feature geometry has a non-array coordinate.",
              )
          }
          let longitude = match values[0] {
            Number(value, ..) => value
            _ =>
              raise @base.exception(
                "Feature geometry has a non-number coordinate.",
              )
          }
          let latitude = match values[1] {
            Number(value, ..) => value
            _ =>
              raise @base.exception(
                "Feature geometry has a non-number coordinate.",
              )
          }
          points.push(@geometry.Point::{ x: longitude, y: latitude, })
        }
        let polygon = @geometry.Polygon::{ outer: points, inners: [], }
        let bounds = @geometry.envelope(points)
        let time = match @sys.local_time(timezone, utc_seconds) {
          Some(value) => value
          None =>
            raise @base.exception("Failed to convert timezone '{timezone}'.")
        }
        let index = local_times.length()
        local_times.push((polygon, time))
        entries.push((bounds, index))
      }
      _ => ()
    }
  }
  { index: @geometry.RTree::build(entries), local_times, }
}

///|
pub fn Timezoner::lookup(self : Timezoner, point : PointT) -> @sys.LocalTime? {
  for index in self.index.query_covering_point(point) {
    let (polygon, time) = self.local_times[index]
    if @geometry.within_polygon(@geometry.SphericalDegree, point, polygon) {
      return Some(time)
    }
  }
  None
}
