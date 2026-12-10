// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/driving_side_index.hpp, src/extractor/driving_side_index.cpp

///|
#derive(Eq, Debug)
pub(all) enum Mode {
  Off
  Auto
  Always
}

///|
pub(all) enum Classification {
  Yes
  No
  Partially
}

///|
pub(all) struct QueryResult {
  available : Bool
  classification : Classification
}

///|
pub fn QueryResult::ok(self : QueryResult) -> Bool {
  self.available
}

///|
pub(open) trait Index {
  fn classify_point(Self, Double, Double) -> QueryResult
  fn classify_bbox(Self, Double, Double, Double, Double) -> QueryResult
}

///|
pub fn parse_mode(name : String) -> Mode? {
  match name {
    "off" => Some(Mode::Off)
    "auto" => Some(Mode::Auto)
    "on" => Some(Mode::Always)
    _ => None
  }
}

///|
pub(all) struct WayNode {
  location : (Double, Double)?
}

///|
pub fn WayNode::new(location : (Double, Double)?) -> WayNode {
  { location, }
}

///|
pub(all) struct DrivingWay {
  nodes : Array[WayNode]
}

///|
pub fn DrivingWay::new(nodes : Array[WayNode]) -> DrivingWay {
  { nodes, }
}

///|
pub struct DrivingSideIndex {
  priv mode : Mode
  priv mut classifier : &Index?
  priv create_index : (() -> &Index?)?
  priv mut min_lat : Double?
  priv mut min_lon : Double?
  priv mut max_lat : Double?
  priv mut max_lon : Double?
  priv mut settled : Bool
  priv mut settled_side : Bool?
}

///|
/// Creates the driving side index. If provided, the factory is called lazily
/// and may return `None` when its classifier is unavailable.
pub fn DrivingSideIndex::new(
  mode : Mode,
  classifier~ : &Index? = None,
  create_index? : () -> &Index?,
) -> DrivingSideIndex {
  let index = {
    mode,
    classifier,
    create_index,
    min_lat: None,
    min_lon: None,
    max_lat: None,
    max_lon: None,
    settled: false,
    settled_side: None,
  }
  if mode == Mode::Always {
    @base.Log::new(@base.LogInfo)
    .write("Driving side: classifying every way")
    .flush()
  }
  index
}

///|
fn DrivingSideIndex::get_index(self : DrivingSideIndex) -> &Index? {
  if self.classifier is None {
    self.classifier = match self.create_index {
      Some(create) => create()
      None => None
    }
    if self.classifier is None {
      @base.Log::new(@base.LogWarning)
      .write(
        "Could not create a driving side index for this thread; driving side falls back to the profile default",
      )
      .flush()
    }
  }
  self.classifier
}

///|
fn valid_location(lat : Double, lon : Double) -> Bool {
  lat >= -90.0 && lat <= 90.0 && lon >= -180.0 && lon <= 180.0
}

///|
pub fn DrivingSideIndex::enabled(self : DrivingSideIndex) -> Bool {
  self.mode != Mode::Off
}

///|
pub fn DrivingSideIndex::observes_nodes(self : DrivingSideIndex) -> Bool {
  self.mode == Mode::Auto
}

///|
pub fn DrivingSideIndex::needs_way_lookups(self : DrivingSideIndex) -> Bool {
  self.mode != Mode::Off
}

///|
pub fn DrivingSideIndex::observe_nodes(
  self : DrivingSideIndex,
  nodes : Array[(Double, Double)?],
) -> Unit {
  if self.mode == Mode::Auto {
    for location in nodes {
      match location {
        Some((lat, lon)) if valid_location(lat, lon) => {
          self.min_lat = Some(
            match self.min_lat {
              Some(value) => if lat < value { lat } else { value }
              None => lat
            },
          )
          self.min_lon = Some(
            match self.min_lon {
              Some(value) => if lon < value { lon } else { value }
              None => lon
            },
          )
          self.max_lat = Some(
            match self.max_lat {
              Some(value) => if lat > value { lat } else { value }
              None => lat
            },
          )
          self.max_lon = Some(
            match self.max_lon {
              Some(value) => if lon > value { lon } else { value }
              None => lon
            },
          )
        }
        _ => ()
      }
    }
  }
}

///|
fn side_from_result(result : QueryResult) -> Bool? {
  if !result.ok() {
    None
  } else {
    match result.classification {
      Classification::Yes => Some(true)
      Classification::No => Some(false)
      Classification::Partially => None
    }
  }
}

///|
fn DrivingSideIndex::settle(self : DrivingSideIndex) -> Unit {
  if !self.settled {
    self.settled = true
    if (self.min_lat, self.min_lon, self.max_lat, self.max_lon)
      is (Some(min_lat), Some(min_lon), Some(max_lat), Some(max_lon)) {
      if self.get_index() is Some(index) {
        self.settled_side = side_from_result(
          index.classify_bbox(min_lat, min_lon, max_lat, max_lon),
        )
      }
      match self.settled_side {
        Some(true) =>
          @base.Log::new(@base.LogInfo)
          .write(
            "Driving side: every node in the extract lies where traffic drives on the left",
          )
          .flush()
        Some(false) =>
          @base.Log::new(@base.LogInfo)
          .write(
            "Driving side: every node in the extract lies where traffic drives on the right",
          )
          .flush()
        None =>
          @base.Log::new(@base.LogInfo)
          .write(
            "Driving side: the extract spans both sides, classifying every way",
          )
          .flush()
      }
    } else {
      @base.Log::new(@base.LogInfo)
      .write("Driving side: no node locations were seen, classifying every way")
      .flush()
    }
  }
}

///|
pub fn DrivingSideIndex::is_left_hand_traffic(
  self : DrivingSideIndex,
  way : DrivingWay,
) -> Bool? {
  if self.mode == Mode::Off {
    None
  } else {
    if self.mode == Mode::Auto {
      self.settle()
      match self.settled_side {
        Some(side) => return Some(side)
        None => ()
      }
    }
    match self.get_index() {
      None => None
      Some(index) => {
        for i = way.nodes.length() - 1; i >= 0; i = i - 1 {
          match way.nodes[i].location {
            Some((lat, lon)) if valid_location(lat, lon) =>
              return side_from_result(index.classify_point(lat, lon))
            _ => ()
          }
        }
        None
      }
    }
  }
}
