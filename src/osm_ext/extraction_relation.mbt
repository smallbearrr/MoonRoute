// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_relation.hpp, src/extractor/extraction_relation.cpp

///|
pub type RelIdType = Int64

///|
pub type MemberIdType = Int64

///|
pub struct RelationMember {
  priv member_ref : MemberIdType
  priv member_type : @osmium.ItemType
  priv member_role : String
}

///|
pub fn RelationMember::new(
  member_ref : MemberIdType,
  member_type : @osmium.ItemType,
) -> RelationMember {
  { member_ref, member_type, member_role: "", }
}

///|
pub fn RelationMember::from_osmium(
  entry : @osmium.RelationMember,
) -> RelationMember {
  {
    member_ref: entry.ref,
    member_type: entry.member_type,
    member_role: entry.role,
  }
}

///|
pub fn RelationMember::ref(self : RelationMember) -> MemberIdType {
  self.member_ref
}

///|
pub fn RelationMember::item_type(self : RelationMember) -> @osmium.ItemType {
  self.member_type
}

///|
pub fn RelationMember::role(self : RelationMember) -> String {
  self.member_role
}

///|
fn item_type_order(item_type : @osmium.ItemType) -> Int32 {
  match item_type {
    Undefined => 0
    Node => 1
    Way => 2
    Relation => 3
    Area => 4
    Changeset => 5
  }
}

///|
pub impl Compare for RelationMember with fn compare(self, other) {
  let by_ref = self.member_ref.compare(other.member_ref)
  if by_ref != 0 {
    by_ref
  } else {
    item_type_order(self.member_type).compare(
      item_type_order(other.member_type),
    )
  }
}

///|
pub impl Eq for RelationMember with fn equal(self, other) {
  Compare::compare(self, other) == 0
}

///|
pub struct Relation {
  priv relation_id : RelIdType
  priv relation_version : UInt32
  priv relation_tags : @sorted_map.SortedMap[String, String]
  priv relation_members : Array[RelationMember]
  priv mut sorted : Bool
}

///|
pub fn Relation::new(relation : @osmium.Relation) -> Relation {
  relation_from_osmium(relation, text => text)
}

///|
fn relation_from_osmium(
  relation : @osmium.Relation,
  intern : (String) -> String,
) -> Relation {
  let relation_tags = @sorted_map.SortedMap([])
  for tag in relation.tags.iter() {
    if !relation_tags.contains(tag.key) {
      relation_tags[intern(tag.key)] = intern(tag.value)
    }
  }
  let relation_members = relation.members.map(entry => {
    member_ref: entry.ref,
    member_type: entry.member_type,
    member_role: intern(entry.role),
  })
  {
    relation_id: relation.id,
    relation_version: relation.version,
    relation_tags,
    relation_members,
    sorted: false,
  }
}

///|
pub fn Relation::id(self : Relation) -> RelIdType {
  self.relation_id
}

///|
pub fn Relation::item_type(_self : Relation) -> @osmium.ItemType {
  @osmium.ItemType::Relation
}

///|
pub fn Relation::version(self : Relation) -> UInt32 {
  self.relation_version
}

///|
pub impl @osmium.OsmObject for Relation with fn id(self) {
  self.relation_id
}

///|
pub impl @osmium.OsmObject for Relation with fn item_type(self) {
  Relation::item_type(self)
}

///|
pub impl @osmium.OsmObject for Relation with fn version(self) {
  self.relation_version
}

///|
pub impl @osmium.OsmObject for Relation with fn tags(self) {
  let tags : Array[@osmium.Tag] = []
  for (key, value) in self.relation_tags.iter() {
    tags.push({ key, value, })
  }
  @osmium.TagList::new(values=tags)
}

///|
pub fn Relation::get_value_by_key(self : Relation, key : String) -> String? {
  self.relation_tags.get(key)
}

///|
pub fn Relation::get_value_by_key_default(
  self : Relation,
  key : String,
  default_value : String,
) -> String {
  self.get_value_by_key(key).unwrap_or(default_value)
}

///|
pub fn Relation::members(self : Relation) -> ArrayView[RelationMember] {
  self.relation_members[:]
}

///|
pub fn Relation::get_member_role(
  self : Relation,
  entry : RelationMember,
) -> String? {
  if !self.sorted {
    self.relation_members.mut_view().stable_sort()
    self.sorted = true
  }
  match self.relation_members.binary_search(entry) {
    Ok(index) => Some(self.relation_members[index].role())
    Err(_) => None
  }
}

///|
pub fn Relation::get_member_role_for_object(
  self : Relation,
  object : &@osmium.OsmObject,
) -> String? {
  self.get_member_role(RelationMember::new(object.id(), object.item_type()))
}

///|
pub struct ExtractionRelationContainer {
  priv relations : Map[RelIdType, Relation]
  priv parents : Map[(Int32, MemberIdType), Array[RelIdType]]
  priv strings : Map[String, String]
}

///|
pub fn ExtractionRelationContainer::new() -> ExtractionRelationContainer {
  { relations: {}, parents: {}, strings: {}, }
}

///|
pub fn ExtractionRelationContainer::add_relation(
  self : ExtractionRelationContainer,
  relation : @osmium.Relation,
) -> Unit {
  if self.relations.contains(relation.id) {
    return
  }
  for entry in relation.members {
    self.add_relation_member(relation.id, entry.ref, entry.member_type)
  }
  let stored = relation_from_osmium(relation, text => {
    match self.strings.get(text) {
      Some(shared) => shared
      None => {
        self.strings[text] = text
        text
      }
    }
  })
  self.relations[relation.id] = stored
}

///|
pub fn ExtractionRelationContainer::add_relation_member(
  self : ExtractionRelationContainer,
  relation_id : RelIdType,
  member_id : MemberIdType,
  member_type : @osmium.ItemType,
) -> Unit {
  let key = (item_type_order(member_type), member_id)
  match self.parents.get(key) {
    Some(ids) => ids.push(relation_id)
    None => self.parents[key] = [relation_id]
  }
}

///|
pub fn ExtractionRelationContainer::get_relations_num(
  self : ExtractionRelationContainer,
) -> Int32 {
  self.relations.length()
}

///|
pub fn ExtractionRelationContainer::_get_relations_for(
  self : ExtractionRelationContainer,
  member_id : MemberIdType,
  member_type : @osmium.ItemType,
) -> ArrayView[RelIdType] {
  let (id, item_type) = match member_type {
    Area => {
      let original_type : @osmium.ItemType = if (member_id & 1L) != 0L {
        Relation
      } else {
        Way
      }
      (member_id / 2L, original_type)
    }
    _ => (member_id, member_type)
  }
  match self.parents.get((item_type_order(item_type), id)) {
    Some(ids) => ids[:]
    None => []
  }
}

///|
pub fn ExtractionRelationContainer::get_relations_for(
  self : ExtractionRelationContainer,
  object : &@osmium.OsmObject,
) -> ArrayView[RelIdType] {
  self._get_relations_for(object.id(), object.item_type())
}

///|
pub fn ExtractionRelationContainer::get_relation(
  self : ExtractionRelationContainer,
  relation_id : RelIdType,
) -> Relation raise @base.Exception {
  match self.relations.get(relation_id) {
    Some(relation) => relation
    None => raise @base.exception("Can't find relation data for \{relation_id}")
  }
}

///|
pub fn get_osmium_member_role(
  relation : @osmium.Relation,
  object : &@osmium.OsmObject,
) -> String? {
  let id = object.id()
  let item_type = item_type_order(object.item_type())
  for entry in relation.members {
    if entry.ref == id && item_type_order(entry.member_type) == item_type {
      return Some(entry.role)
    }
  }
  None
}

///|
pub fn get_osmium_relation_members(
  relation : @osmium.Relation,
) -> Array[RelationMember] {
  relation.members.map(RelationMember::from_osmium)
}
