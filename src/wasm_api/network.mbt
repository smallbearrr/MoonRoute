// MoonRoute infrastructure, no OSRM source.

///|
const SEGMENT_LIMIT = 8000

///|
priv struct NetworkPreview {
  base_path : String
  tree : @ds.StaticRTree[@storage.SearchTreeSegment]
  bounds : Array[Double]?
}

///|
let uploaded_preview : Ref[NetworkPreview?] = Ref(None)

///|
fn load_preview(storage : @storage.StorageConfig) -> NetworkPreview raise {
  let base_path = storage.io_config.base_path
  if uploaded_preview.val is Some(existing) && existing.base_path == base_path {
    return existing
  }
  let coordinates = @model.read_node_coordinates(
    storage.get_path(".osrm.nbg_nodes"),
  )
  guard coordinates.all(coordinate => coordinate.is_valid()) else {
    raise @base.exception("The road network contains invalid coordinates.")
  }
  let count = coordinates.length().reinterpret_as_uint()
  let leaves = @ds.StaticRTree::open_file(
    storage.get_path(".osrm.fileIndex"),
    @base.VectorView::new(coordinates),
    bytes => @ds.RTreeEdgeData::from_bytes(bytes),
  )
  for leaf in leaves.objects {
    let (u, v) = @ds.RTreeEdgeData::endpoints(leaf)
    guard u < count && v < count else {
      raise @base.exception("A road segment references a missing coordinate.")
    }
  }
  let tree = @model.read_ram_index(storage.get_path(".osrm.ramIndex"), leaves)
  let mut west = 180.0
  let mut south = 90.0
  let mut east = -180.0
  let mut north = -90.0
  for coordinate in coordinates {
    let point = @geo.FloatCoordinate::from_coordinate(coordinate)
    west = west.min(point.lon.0)
    south = south.min(point.lat.0)
    east = east.max(point.lon.0)
    north = north.max(point.lat.0)
  }
  let bounds = if coordinates.is_empty() {
    None
  } else {
    Some([west, south, east, north])
  }
  let loaded = { base_path, tree, bounds, }
  uploaded_preview.val = Some(loaded)
  loaded
}

///|
fn point_json(x : Double, y : Double) -> Json {
  Json::array([Json::number(x), Json::number(y)])
}

///|
fn clipped_segment(
  a : @geo.Coordinate,
  b : @geo.Coordinate,
  west : Double,
  south : Double,
  east : Double,
  north : Double,
) -> Json? {
  let start = @geo.FloatCoordinate::from_coordinate(a)
  let end = @geo.FloatCoordinate::from_coordinate(b)
  let x = start.lon.0
  let y = start.lat.0
  let dx = end.lon.0 - x
  let dy = end.lat.0 - y
  let mut enter = 0.0
  let mut exit = 1.0
  // Clip the segment's parameter interval to each side of the box.
  for
    (direction, distance) in [
      (-dx, x - west),
      (dx, east - x),
      (-dy, y - south),
      (dy, north - y),
    ] {
    if direction < 0.0 {
      enter = enter.max(distance / direction)
    } else if direction > 0.0 {
      exit = exit.min(distance / direction)
    } else if distance < 0.0 {
      return None
    }
    if enter > exit {
      return None
    }
  }
  Some(
    Json::array([
      point_json(x + enter * dx, y + enter * dy),
      point_json(x + exit * dx, y + exit * dy),
    ]),
  )
}

///|
fn preview_response(data : NetworkPreview, bbox : Json) -> String raise {
  let segments : Array[Json] = []
  let mut truncated = false
  if !(bbox is Null) {
    guard bbox
      is Array(
        [
          Number(west, ..),
          Number(south, ..),
          Number(east, ..),
          Number(north, ..),
        ],
      ) &&
      -180.0 <= west &&
      west <= east &&
      east <= 180.0 &&
      -90.0 <= south &&
      south <= north &&
      north <= 90.0 else {
      raise @base.exception(
        "bbox must be [west, south, east, north] in degrees",
      )
    }
    let box = @geo.RectangleInt2D::from_floating(
      @geo.FloatLongitude(west),
      @geo.FloatLongitude(east),
      @geo.FloatLatitude(south),
      @geo.FloatLatitude(north),
    )
    for edge in data.tree.search_in_box(box) {
      let (u, v) = @ds.RTreeEdgeData::endpoints(edge)
      let a = data.tree.coordinates[u.reinterpret_as_int()]
      let b = data.tree.coordinates[v.reinterpret_as_int()]
      if clipped_segment(a, b, west, south, east, north) is Some(segment) {
        if segments.length() == SEGMENT_LIMIT {
          truncated = true
          break
        }
        segments.push(segment)
      }
    }
  }
  Json::object({
    "code": Json::string("Ok"),
    "segments": Json::array(segments),
    "truncated": Json::boolean(truncated),
    "bounds": data.bounds
    .map(bounds => Json::array(bounds.map(number => Json::number(number))))
    .unwrap_or(Json::null()),
  }).stringify()
}

///|
pub fn network(bbox_json : String) -> String {
  try {
    let request = read_json(bbox_json)
    let (path, bbox) = match request {
      Object(options) => {
        let path = match options.get("path") {
          None => None
          Some(String(path)) if !path.is_empty() && !path.contains_code_unit(0) =>
            Some(path)
          _ => raise @base.exception("path must be a non-empty string")
        }
        (path, options.get("bbox").unwrap_or(Json::null()))
      }
      _ => (None, request)
    }
    let data = match path {
      Some(path) => {
        let storage = dataset_config(path)
        if session.val is Some(current) &&
          current.network.base_path == storage.io_config.base_path {
          current.network
        } else {
          load_preview(storage) catch {
            error => return response_error("DataError", error_message(error))
          }
        }
      }
      None => {
        guard session.val is Some(current) else { return engine_not_open() }
        current.network
      }
    }
    preview_response(data, bbox)
  } catch {
    error => response_error("InvalidQuery", error_message(error))
  }
}
