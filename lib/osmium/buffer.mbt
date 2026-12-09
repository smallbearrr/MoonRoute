// MoonRoute infrastructure, no OSRM source.

///|
pub(all) enum Item {
  Node(Node)
  Way(Way)
  Relation(Relation)
  Area(Area)
}

///|
pub fn Item::item_type(self : Item) -> ItemType {
  match self {
    Node(_) => ItemType::Node
    Way(_) => ItemType::Way
    Relation(_) => ItemType::Relation
    Area(_) => ItemType::Area
  }
}

///|
pub fn Item::id(self : Item) -> Int64 {
  match self {
    Node(value) => value.id
    Way(value) => value.id
    Relation(value) => value.id
    Area(value) => value.id
  }
}

///|
pub fn Item::version(self : Item) -> UInt32 {
  match self {
    Node(value) => value.version
    Way(value) => value.version
    Relation(value) => value.version
    Area(value) => value.version
  }
}

///|
pub fn Item::tags(self : Item) -> TagList {
  match self {
    Node(value) => value.tags
    Way(value) => value.tags
    Relation(value) => value.tags
    Area(value) => value.tags
  }
}

///|
pub impl OsmObject for Item with fn id(self) {
  self.id()
}

///|
pub impl OsmObject for Item with fn item_type(self) {
  self.item_type()
}

///|
pub impl OsmObject for Item with fn version(self) {
  self.version()
}

///|
pub impl OsmObject for Item with fn tags(self) {
  self.tags()
}

///|
pub struct Buffer {
  priv items : Array[Item]
}

///|
pub fn Buffer::new() -> Buffer {
  Buffer::{ items: [], }
}

///|
pub fn Buffer::len(self : Buffer) -> Int32 {
  self.items.length()
}

///|
pub fn Buffer::get(self : Buffer, index : Int32) -> Item {
  self.items[index]
}

///|
pub fn Buffer::iter(self : Buffer) -> Iter[Item] {
  self.items.iter()
}

///|
pub fn Buffer::nodes(self : Buffer) -> Array[Node] {
  let result = []
  for item in self.items {
    match item {
      Node(value) => result.push(value)
      _ => ()
    }
  }
  result
}

///|
pub fn Buffer::ways(self : Buffer) -> Array[Way] {
  let result = []
  for item in self.items {
    match item {
      Way(value) => result.push(value)
      _ => ()
    }
  }
  result
}

///|
pub fn Buffer::relations(self : Buffer) -> Array[Relation] {
  let result = []
  for item in self.items {
    match item {
      Relation(value) => result.push(value)
      _ => ()
    }
  }
  result
}

///|
pub fn Buffer::areas(self : Buffer) -> Array[Area] {
  let result = []
  for item in self.items {
    match item {
      Area(value) => result.push(value)
      _ => ()
    }
  }
  result
}

///|
pub fn Buffer::push(self : Buffer, item : Item) -> Int32 {
  let position = self.items.length()
  self.items.push(item)
  position
}

///|
pub fn Buffer::add_node(
  self : Buffer,
  id~ : Int64,
  version~ : UInt32 = 0,
  location~ : Location = Location::undefined(),
  tags~ : Array[(String, String)] = [],
  user~ : String = "",
  visible~ : Bool = true,
  timestamp~ : Int64 = 0,
  uid~ : Int32 = 0,
  changeset~ : Int64 = 0,
) -> Int32 {
  self.push(
    Item::Node(Node::{
      id,
      version,
      visible,
      timestamp,
      uid,
      changeset,
      user,
      tags: tags_from_pairs(tags),
      location,
    }),
  )
}

///|
pub fn Buffer::add_way(
  self : Buffer,
  id~ : Int64,
  nodes~ : Array[NodeRef],
  tags~ : Array[(String, String)] = [],
  version~ : UInt32 = 0,
  user~ : String = "",
  visible~ : Bool = true,
  timestamp~ : Int64 = 0,
  uid~ : Int32 = 0,
  changeset~ : Int64 = 0,
) -> Int32 {
  self.push(
    Item::Way(Way::{
      id,
      version,
      visible,
      timestamp,
      uid,
      changeset,
      user,
      tags: tags_from_pairs(tags),
      nodes,
    }),
  )
}

///|
pub fn Buffer::add_relation(
  self : Buffer,
  id~ : Int64,
  members~ : Array[RelationMember],
  tags~ : Array[(String, String)] = [],
  version~ : UInt32 = 0,
  user~ : String = "",
  visible~ : Bool = true,
  timestamp~ : Int64 = 0,
  uid~ : Int32 = 0,
  changeset~ : Int64 = 0,
) -> Int32 {
  self.push(
    Item::Relation(Relation::{
      id,
      version,
      visible,
      timestamp,
      uid,
      changeset,
      user,
      tags: tags_from_pairs(tags),
      members,
    }),
  )
}

///|
pub fn Buffer::add_area(
  self : Buffer,
  id~ : Int64,
  rings~ : Array[AreaRing],
  tags~ : Array[(String, String)] = [],
  version~ : UInt32 = 0,
  user~ : String = "",
  visible~ : Bool = true,
  timestamp~ : Int64 = 0,
  uid~ : Int32 = 0,
  changeset~ : Int64 = 0,
) -> Int32 {
  self.push(
    Item::Area(Area::{
      id,
      version,
      visible,
      timestamp,
      uid,
      changeset,
      user,
      tags: tags_from_pairs(tags),
      rings,
    }),
  )
}

///|
fn tags_from_pairs(pairs : Array[(String, String)]) -> TagList {
  TagList::{
    values: pairs.map(fn(pair) { Tag::{ key: pair.0, value: pair.1, } }),
  }
}

///|
fn push_node(
  buffer : Buffer,
  id : Int64,
  meta : Metadata,
  tags : TagList,
  location : Location,
) -> Unit {
  ignore(
    buffer.push(
      Node({
        id,
        version: meta.version,
        visible: meta.visible,
        timestamp: meta.timestamp,
        uid: meta.uid,
        changeset: meta.changeset,
        user: meta.user,
        tags,
        location,
      }),
    ),
  )
}

///|
fn push_way(
  buffer : Buffer,
  id : Int64,
  meta : Metadata,
  tags : TagList,
  nodes : Array[NodeRef],
) -> Unit {
  ignore(
    buffer.push(
      Way({
        id,
        version: meta.version,
        visible: meta.visible,
        timestamp: meta.timestamp,
        uid: meta.uid,
        changeset: meta.changeset,
        user: meta.user,
        tags,
        nodes,
      }),
    ),
  )
}

///|
fn push_relation(
  buffer : Buffer,
  id : Int64,
  meta : Metadata,
  tags : TagList,
  members : Array[RelationMember],
) -> Unit {
  ignore(
    buffer.push(
      Relation({
        id,
        version: meta.version,
        visible: meta.visible,
        timestamp: meta.timestamp,
        uid: meta.uid,
        changeset: meta.changeset,
        user: meta.user,
        tags,
        members,
      }),
    ),
  )
}
