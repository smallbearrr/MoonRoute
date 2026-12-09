// MoonRoute infrastructure, no OSRM source.

///|
pub(all) enum ItemType {
  Undefined
  Node
  Way
  Relation
  Area
  Changeset
}

///|
pub suberror InvalidLocation {
  InvalidLocation(String)
}

///|
pub suberror NotFound {
  NotFound(String)
}

///|
pub suberror OsmError {
  OsmError(String)
}

///|
pub(all) struct Location {
  mut x : Int32
  mut y : Int32
}

///|
pub fn Location::new(lon~ : Double, lat~ : Double) -> Location {
  Location::{ x: round_coordinate(lon), y: round_coordinate(lat), }
}

///|
pub fn Location::undefined() -> Location {
  Location::{ x: 2147483647, y: 2147483647, }
}

///|
fn round_coordinate(value : Double) -> Int32 {
  if value >= 0.0 {
    (value * 10000000.0 + 0.5).to_int()
  } else {
    (value * 10000000.0 - 0.5).to_int()
  }
}

///|
pub fn Location::is_defined(self : Location) -> Bool {
  self.x != 2147483647 && self.y != 2147483647
}

///|
pub fn Location::valid(self : Location) -> Bool {
  self.is_defined() &&
  self.x >= -1800000000 &&
  self.x <= 1800000000 &&
  self.y >= -900000000 &&
  self.y <= 900000000
}

///|
pub fn Location::lon(self : Location) -> Double raise InvalidLocation {
  if !self.valid() {
    raise InvalidLocation::InvalidLocation("invalid location")
  }
  self.lon_without_check()
}

///|
pub fn Location::lat(self : Location) -> Double raise InvalidLocation {
  if !self.valid() {
    raise InvalidLocation::InvalidLocation("invalid location")
  }
  self.lat_without_check()
}

///|
pub fn Location::lon_without_check(self : Location) -> Double {
  self.x.to_double() / 10000000.0
}

///|
pub fn Location::lat_without_check(self : Location) -> Double {
  self.y.to_double() / 10000000.0
}

///|
pub fn Location::set_lon(self : Location, value : Double) -> Unit {
  self.x = round_coordinate(value)
}

///|
pub fn Location::set_lat(self : Location, value : Double) -> Unit {
  self.y = round_coordinate(value)
}

///|
pub impl Eq for Location with fn equal(self, other) {
  self.x == other.x && self.y == other.y
}

///|
pub impl Compare for Location with fn compare(self, other) {
  if self.x < other.x {
    -1
  } else if self.x > other.x {
    1
  } else if self.y < other.y {
    -1
  } else if self.y > other.y {
    1
  } else {
    0
  }
}

///|
pub(all) struct Box {
  mut bottom_left : Location
  mut top_right : Location
}

///|
pub fn Box::new() -> Box {
  Box::{ bottom_left: Location::undefined(), top_right: Location::undefined(), }
}

///|
pub fn Box::valid(self : Box) -> Bool {
  self.bottom_left.is_defined() &&
  self.top_right.is_defined() &&
  self.bottom_left.x <= self.top_right.x &&
  self.bottom_left.y <= self.top_right.y
}

///|
pub fn Box::extend_location(self : Box, location : Location) -> Unit {
  if location.is_defined() {
    if !self.valid() {
      self.bottom_left = Location::{ x: location.x, y: location.y, }
      self.top_right = Location::{ x: location.x, y: location.y, }
    } else {
      self.bottom_left.x = min_int(self.bottom_left.x, location.x)
      self.bottom_left.y = min_int(self.bottom_left.y, location.y)
      self.top_right.x = max_int(self.top_right.x, location.x)
      self.top_right.y = max_int(self.top_right.y, location.y)
    }
  }
}

///|
pub fn Box::extend_box(self : Box, other : Box) -> Unit {
  if other.valid() {
    self.extend_location(other.bottom_left)
    self.extend_location(other.top_right)
  }
}

///|
pub fn Box::contains(self : Box, location : Location) -> Bool {
  self.valid() &&
  location.is_defined() &&
  location.x >= self.bottom_left.x &&
  location.x <= self.top_right.x &&
  location.y >= self.bottom_left.y &&
  location.y <= self.top_right.y
}

///|
fn min_int(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn max_int(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}

///|
pub(all) struct Tag {
  key : String
  value : String
}

///|
pub struct TagList {
  priv values : Array[Tag]
}

///|
pub fn TagList::new(values~ : Array[Tag] = []) -> TagList {
  TagList::{ values: values.copy(), }
}

///|
pub fn TagList::get_value_by_key(self : TagList, key : String) -> String? {
  for tag in self.values {
    if tag.key == key {
      return Some(tag.value)
    }
  }
  None
}

///|
pub fn TagList::get_value_or(
  self : TagList,
  key : String,
  default : String,
) -> String {
  match self.get_value_by_key(key) {
    Some(value) => value
    None => default
  }
}

///|
pub fn TagList::has_key(self : TagList, key : String) -> Bool {
  self.get_value_by_key(key) is Some(_)
}

///|
pub fn TagList::iter(self : TagList) -> Iter[Tag] {
  self.values.iter()
}

///|
pub fn TagList::size(self : TagList) -> Int32 {
  self.values.length()
}

///|
pub(all) struct NodeRef {
  mut ref : Int64
  mut location : Location
}

///|
pub fn NodeRef::new(
  ref~ : Int64,
  location~ : Location = Location::undefined(),
) -> NodeRef {
  NodeRef::{ ref, location, }
}

///|
pub fn NodeRef::positive_ref(self : NodeRef) -> UInt64 {
  if self.ref < 0 {
    (0L - self.ref).reinterpret_as_uint64()
  } else {
    self.ref.reinterpret_as_uint64()
  }
}

///|
pub fn NodeRef::set_location(self : NodeRef, location : Location) -> Unit {
  self.location = location
}

///|
pub impl Eq for NodeRef with fn equal(self, other) {
  self.ref == other.ref
}

///|
pub impl Compare for NodeRef with fn compare(self, other) {
  if self.ref < other.ref {
    -1
  } else if self.ref > other.ref {
    1
  } else {
    0
  }
}

///|
pub(all) struct RelationMember {
  mut ref : Int64
  member_type : ItemType
  role : String
}

///|
pub fn RelationMember::new(
  ref~ : Int64,
  member_type~ : ItemType,
  role~ : String = "",
) -> RelationMember {
  RelationMember::{ ref, member_type, role, }
}

///|
pub(all) struct Node {
  id : Int64
  version : UInt32
  visible : Bool
  timestamp : Int64
  uid : Int32
  changeset : Int64
  user : String
  tags : TagList
  location : Location
}

///|
pub(all) struct Way {
  id : Int64
  version : UInt32
  visible : Bool
  timestamp : Int64
  uid : Int32
  changeset : Int64
  user : String
  tags : TagList
  nodes : Array[NodeRef]
}

///|
pub(all) struct Relation {
  id : Int64
  version : UInt32
  visible : Bool
  timestamp : Int64
  uid : Int32
  changeset : Int64
  user : String
  tags : TagList
  members : Array[RelationMember]
}

///|
pub(all) struct AreaRing {
  outer : Array[NodeRef]
  inners : Array[Array[NodeRef]]
}

///|
pub(all) struct Area {
  id : Int64
  version : UInt32
  visible : Bool
  timestamp : Int64
  uid : Int32
  changeset : Int64
  user : String
  tags : TagList
  rings : Array[AreaRing]
}

///|
pub(open) trait OsmObject {
  fn id(Self) -> Int64
  fn item_type(Self) -> ItemType
  fn version(Self) -> UInt32
  fn tags(Self) -> TagList
}

///|
pub impl OsmObject for Node with fn id(self) {
  self.id
}

///|
pub impl OsmObject for Node with fn item_type(_self) {
  ItemType::Node
}

///|
pub impl OsmObject for Node with fn version(self) {
  self.version
}

///|
pub impl OsmObject for Node with fn tags(self) {
  self.tags
}

///|
pub impl OsmObject for Way with fn id(self) {
  self.id
}

///|
pub impl OsmObject for Way with fn item_type(_self) {
  ItemType::Way
}

///|
pub impl OsmObject for Way with fn version(self) {
  self.version
}

///|
pub impl OsmObject for Way with fn tags(self) {
  self.tags
}

///|
pub impl OsmObject for Relation with fn id(self) {
  self.id
}

///|
pub impl OsmObject for Relation with fn item_type(_self) {
  ItemType::Relation
}

///|
pub impl OsmObject for Relation with fn version(self) {
  self.version
}

///|
pub impl OsmObject for Relation with fn tags(self) {
  self.tags
}

///|
pub impl OsmObject for Area with fn id(self) {
  self.id
}

///|
pub impl OsmObject for Area with fn item_type(_self) {
  ItemType::Area
}

///|
pub impl OsmObject for Area with fn version(self) {
  self.version
}

///|
pub impl OsmObject for Area with fn tags(self) {
  self.tags
}

///|
pub fn Way::is_closed(self : Way) -> Bool {
  self.nodes.length() >= 2 &&
  self.ends_have_same_id() &&
  self.nodes[0].location == self.nodes[self.nodes.length() - 1].location
}

///|
pub fn Way::ends_have_same_id(self : Way) -> Bool {
  !self.nodes.is_empty() &&
  self.nodes[0].ref == self.nodes[self.nodes.length() - 1].ref
}

///|
pub fn Area::from_way(self : Area) -> Bool {
  self.id % 2 == 0
}

///|
pub fn Area::orig_id(self : Area) -> Int64 {
  if self.from_way() {
    self.id / 2
  } else {
    (self.id - 1) / 2
  }
}

///|
pub fn Area::outer_rings(self : Area) -> Array[Array[NodeRef]] {
  self.rings.map(fn(ring) { ring.outer })
}

///|
pub fn Area::inner_rings(
  self : Area,
  outer_index : Int32,
) -> Array[Array[NodeRef]] {
  self.rings[outer_index].inners
}

///|
pub fn Area::num_rings(self : Area) -> (Int32, Int32) {
  let mut inner_count = 0
  for ring in self.rings {
    inner_count += ring.inners.length()
  }
  (self.rings.length(), inner_count)
}

///|
pub fn RelationMember::set_ref(self : RelationMember, value : Int64) -> Unit {
  self.ref = value
}
