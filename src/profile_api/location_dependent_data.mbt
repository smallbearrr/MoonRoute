// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/location_dependent_data.hpp, src/extractor/location_dependent_data.cpp

///|
pub type PointT = @geometry.Point

///|
pub type SegmentT = @geometry.Segment

///|
pub type PolygonT = @geometry.Polygon[PointT]

///|
pub type PolygonBandsT = Array[Array[SegmentT]]

///|
pub type BoxT = @geometry.Box

///|
pub type PolygonPositionT = Int32

///|
#derive(Eq, Debug)
pub(all) enum PropertyT {
  Empty
  Number(Double)
  String(String)
  Bool(Bool)
}

///|
pub type PropertiesT = Map[String, PropertyT]

///|
pub type RTreeT = @geometry.RTree[PolygonPositionT]

///|
struct IndexedPolygon {
  bands : PolygonBandsT
  property_index : Int32
  bounds : BoxT
}

///|
pub(all) struct LocationDependentData {
  polygons : Array[IndexedPolygon]
  properties : Array[PropertiesT]
  mut tree : RTreeT
}

///|
pub fn LocationDependentData::new(file_paths : Array[String]) -> Self raise {
  let empty_tree : RTreeT = @geometry.RTree::build([])
  let data = LocationDependentData::{
    polygons: [],
    properties: [],
    tree: empty_tree,
  }
  for path in file_paths {
    if path != "" {
      let descriptor = @sys.fileio_open(path, false, false, false, false, false)
      let mut contents = Bytes::make(0, 0)
      let mut done = false
      while !done {
        let buffer = Bytes::make(8192, 0)
        let count = @sys.fileio_read(descriptor, buffer, 8192L)
        if count == 0L {
          done = true
        } else {
          contents = contents +
            Bytes::from_array(buffer[:count.to_int()].to_array())
        }
      }
      @sys.fileio_close(descriptor)
      data.load_json(@utf8.decode(contents))
    }
  }
  let entries : Array[(BoxT, Int32)] = []
  for index, polygon in data.polygons {
    entries.push((polygon.bounds, index))
  }
  data.tree = @geometry.RTree::build(entries)
  @base.Log::new(@base.LogInfo)
  .write(
    "Parsed \{data.properties.length()} location-dependent features with \{data.polygons.length()} GeoJSON polygons",
  )
  .flush()
  @sys.flush_stdout()
  data
}

///|
pub fn LocationDependentData::from_geojson(source : String) -> Self raise {
  let empty_tree : RTreeT = @geometry.RTree::build([])
  let data = LocationDependentData::{
    polygons: [],
    properties: [],
    tree: empty_tree,
  }
  data.load_json(source)
  let entries : Array[(BoxT, Int32)] = []
  for index, polygon in data.polygons {
    entries.push((polygon.bounds, index))
  }
  data.tree = @geometry.RTree::build(entries)
  data
}

///|
fn LocationDependentData::load_json(
  self : LocationDependentData,
  source : String,
) -> Unit raise {
  let document = @json.parse(source)
  let root = match document {
    Object(object) => object
    _ => raise @base.exception("GeoJSON root must be an object")
  }
  let features = match root.get("features") {
    Some(Array(features)) => features
    _ => raise @base.exception("GeoJSON features must be an array")
  }
  for feature in features {
    @ds.validate_feature(feature)
    let feature_object = match feature {
      Object(object) => object
      _ => abort("validated feature")
    }
    let props = match feature_object.get("properties") {
      Some(Object(values)) => values
      _ => abort("validated properties")
    }
    let geometry = match feature_object.get("geometry") {
      Some(Object(value)) => value
      _ => abort("validated geometry")
    }
    let kind = match geometry.get("type") {
      Some(String(value)) => value
      _ => ""
    }
    let coordinates = match geometry.get("coordinates") {
      Some(Array(value)) => value
      _ => []
    }
    if kind == "Polygon" {
      let property_index = self.properties.length()
      self.properties.push(convert_properties(props))
      self.add_polygon(coordinates, property_index)
    } else if kind == "MultiPolygon" {
      let property_index = self.properties.length()
      self.properties.push(convert_properties(props))
      for polygon in coordinates {
        match polygon {
          Array(rings) => self.add_polygon(rings, property_index)
          _ =>
            raise @base.exception(
              "MultiPolygon coordinates must contain polygons",
            )
        }
      }
    }
  }
}

///|
fn convert_properties(properties : Map[String, Json]) -> PropertiesT {
  let converted : PropertiesT = Map([])
  for (key, value) in properties {
    converted[key] = convert_property(value)
  }
  converted
}

///|
fn convert_property(value : Json) -> PropertyT {
  match value {
    String(value) => PropertyT::String(value)
    Number(value) => PropertyT::Number(value)
    True(_) => PropertyT::Bool(true)
    False(_) => PropertyT::Bool(false)
    _ => PropertyT::Empty
  }
}

///|
fn LocationDependentData::add_polygon(
  self : LocationDependentData,
  rings : Array[Json],
  property_index : Int32,
) -> Unit raise {
  guard rings.length() > 0 else {
    raise @base.exception("Polygon has no outer ring")
  }
  let segments : Array[SegmentT] = []
  let mut min_x = 1.7976931348623157e308
  let mut min_y = 1.7976931348623157e308
  let mut max_x = -1.7976931348623157e308
  let mut max_y = -1.7976931348623157e308
  for ring_index, ring_json in rings {
    let ring = match ring_json {
      Array(points) => points
      _ => raise @base.exception("Polygon ring must be an array")
    }
    let points : Array[PointT] = []
    for coordinate in ring {
      @ds.validate_coordinate(coordinate)
      match coordinate {
        Array([Number(x), Number(y)]) => points.push(@geometry.Point::{ x, y, })
        _ => raise @base.exception("Malformed polygon coordinate")
      }
    }
    for i = 1; i < points.length(); i = i + 1 {
      let first = points[i - 1]
      let second = points[i]
      segments.push(@geometry.Segment::{ first, second, })
      if ring_index == 0 {
        min_x = if second.x < min_x { second.x } else { min_x }
        min_y = if second.y < min_y { second.y } else { min_y }
        max_x = if second.x > max_x { second.x } else { max_x }
        max_y = if second.y > max_y { second.y } else { max_y }
      }
    }
  }
  let bounds = @geometry.Box::new(@geometry.Point::{ x: min_x, y: min_y, }, @geometry.Point::{
    x: max_x,
    y: max_y,
  })
  let band_count = (segments.length() / 10).max(1).min(100000)
  let bands : PolygonBandsT = []
  for _ in 0..<band_count {
    bands.push([])
  }
  let dy = (max_y - min_y) / band_count.to_double()
  for segment in segments {
    let low_y = if segment.first.y < segment.second.y {
      segment.first.y
    } else {
      segment.second.y
    }
    let high_y = if segment.first.y > segment.second.y {
      segment.first.y
    } else {
      segment.second.y
    }
    let low_band = ((low_y - min_y) / dy).to_int().min(band_count - 1).max(0)
    let high_band = (((high_y - min_y) / dy).to_int() + 1)
      .min(band_count)
      .max(0)
    for band in low_band..<high_band {
      bands[band].push(segment)
    }
  }
  self.polygons.push(IndexedPolygon::{ bands, property_index, bounds, })
}

///|
pub fn LocationDependentData::empty(self : LocationDependentData) -> Bool {
  self.tree.len() == 0
}

///|
pub fn LocationDependentData::get_property_indexes(
  self : LocationDependentData,
  point : PointT,
) -> Array[Int32] {
  let result : Array[Int32] = []
  for polygon_index in self.tree.query_covering_point(point) {
    let polygon = self.polygons[polygon_index]
    let min_y = polygon.bounds.min_corner.y
    let max_y = polygon.bounds.max_corner.y
    let dy = (max_y - min_y) / polygon.bands.length().to_double()
    let band = ((point.y - min_y) / dy)
      .to_int()
      .min(polygon.bands.length() - 1)
      .max(0)
    let mut inside = false
    for segment in polygon.bands[band] {
      let from_x = segment.first.x
      let from_y = segment.first.y
      let to_x = segment.second.x
      let to_y = segment.second.y
      if to_y == from_y {
        if to_y == point.y &&
          (from_x == point.x || (to_x > point.x) != (from_x > point.x)) {
          inside = true
          break
        }
      } else if (to_y > point.y) != (from_y > point.y) {
        let cross = (point.x - from_x) * (to_y - from_y) -
          (to_x - from_x) * (point.y - from_y)
        if cross == 0.0 {
          inside = true
          break
        }
        if (to_y - from_y > 0.0) == (cross > 0.0) {
          inside = !inside
        }
      }
    }
    if inside {
      result.push(polygon.property_index)
    }
  }
  result
}

///|
pub fn LocationDependentData::find_by_key(
  self : LocationDependentData,
  property_indexes : Array[Int32],
  key : String,
) -> PropertyT {
  for index in property_indexes {
    match self.properties[index].get(key) {
      Some(value) => return value
      None => ()
    }
  }
  Empty
}
