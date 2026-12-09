// MoonRoute infrastructure, no OSRM source.

///|
pub struct LocationIndex {
  priv nonnegative : Map[Int64, Location]
  priv negative : Map[Int64, Location]
}

///|
pub fn LocationIndex::new() -> LocationIndex {
  { nonnegative: {}, negative: {}, }
}

///|
fn LocationIndex::entries(
  self : LocationIndex,
  id : Int64,
) -> Map[Int64, Location] {
  if id < 0L {
    self.negative
  } else {
    self.nonnegative
  }
}

///|
pub fn LocationIndex::set(
  self : LocationIndex,
  id : Int64,
  location : Location,
) -> Unit {
  self.entries(id)[id] = location
}

///|
pub fn LocationIndex::get(
  self : LocationIndex,
  id : Int64,
) -> Location raise NotFound {
  match self.entries(id).get(id) {
    Some(location) => location
    None => raise NotFound::NotFound("node location not found")
  }
}

///|
pub fn LocationIndex::get_noexcept(
  self : LocationIndex,
  id : Int64,
) -> Location {
  match self.entries(id).get(id) {
    Some(location) => location
    None => Location::undefined()
  }
}

///|
pub(open) trait Handler {
  fn node(Self, Node) -> Unit raise = _
  fn way(Self, Way) -> Unit raise = _
  fn relation(Self, Relation) -> Unit raise = _
  fn area(Self, Area) -> Unit raise = _
}

///|
impl Handler with fn node(_self, _node) {
  ()
}

///|
impl Handler with fn way(_self, _way) {
  ()
}

///|
pub struct NodeLocationsForWays {
  priv index : LocationIndex
  priv mut ignore_missing : Bool
}

///|
pub fn NodeLocationsForWays::new(index : LocationIndex) -> NodeLocationsForWays {
  NodeLocationsForWays::{ index, ignore_missing: false, }
}

///|
pub fn NodeLocationsForWays::ignore_errors(self : NodeLocationsForWays) -> Unit {
  self.ignore_missing = true
}

///|
pub impl Handler for NodeLocationsForWays with fn node(self, node) {
  self.index.set(node.id, node.location)
}

///|
pub impl Handler for NodeLocationsForWays with fn way(self, way) {
  for node_ref in way.nodes {
    let location = if self.ignore_missing {
      self.index.get_noexcept(node_ref.ref)
    } else {
      self.index.get(node_ref.ref)
    }
    node_ref.set_location(location)
  }
}

///|
impl Handler with fn relation(_self, _relation) {
  ()
}

///|
impl Handler with fn area(_self, _area) {
  ()
}

///|
pub fn[H : Handler] apply(buffer : Buffer, handler : H) -> Unit raise {
  for item in buffer.iter() {
    match item {
      Node(value) => handler.node(value)
      Way(value) => handler.way(value)
      Relation(value) => handler.relation(value)
      Area(value) => handler.area(value)
    }
  }
}
