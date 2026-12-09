// MoonRoute infrastructure, no OSRM source.

///|
pub struct RelationHandle {
  priv index : Int32
}

///|
pub struct RelationsDatabase {
  priv entries : Array[PendingRelation]
}

///|
priv struct PendingRelation {
  relation : Relation
  mut remaining : Int32
}

///|
pub struct MembersDatabase {
  priv nodes : Array[TrackedMember]
  priv ways : Array[TrackedMember]
  priv arrived_ways : Map[Int64, Way]
}

///|
priv struct TrackedMember {
  handle : RelationHandle
  id : Int64
  ordinal : Int32
  mut arrived : Bool
}

///|
pub(open) trait RelationsManagerHooks {
  fn complete_relation(Self, Relation) -> Unit raise
  fn after_way(Self, Way) -> Unit raise
}

///|
pub struct RelationsManager[M] {
  priv hooks : M
  priv relations : RelationsDatabase
  priv members : MembersDatabase
  priv output : Buffer
  priv mut prepared : Bool
  priv ready : Array[Relation]
  priv mut ready_index : Int32
}

///|
pub struct RelationsHandler[M] {
  priv manager : RelationsManager[M]
}

///|
pub fn[M : RelationsManagerHooks] RelationsManager::new(
  hooks : M,
) -> RelationsManager[M] {
  RelationsManager::{
    hooks,
    relations: RelationsDatabase::{ entries: [], },
    members: MembersDatabase::{ nodes: [], ways: [], arrived_ways: {}, },
    output: Buffer::new(),
    prepared: false,
    ready: [],
    ready_index: 0,
  }
}

///|
/// Registers a relation in the first pass and returns its handle.
pub fn[M] RelationsManager::add_relation(
  self : RelationsManager[M],
  relation : Relation,
) -> RelationHandle {
  let entries = self.relations.entries
  let handle = RelationHandle::{ index: entries.length(), }
  entries.push(PendingRelation::{ relation, remaining: 0, })
  handle
}

///|
/// Registers a node or way occurrence by its position in the relation.
pub fn[M] RelationsManager::track_member(
  self : RelationsManager[M],
  handle : RelationHandle,
  member_type : ItemType,
  id : Int64,
  ordinal : Int32,
) -> Unit {
  let entries = match member_type {
    Node => self.members.nodes
    Way => self.members.ways
    _ => return
  }
  let is_node = member_type is ItemType::Node
  entries.push(TrackedMember::{ handle, id, ordinal, arrived: is_node, })
  if !is_node {
    self.relations.entries[handle.index].remaining += 1
  }
}

///|
/// Sorts the first-pass registrations before feeding the second-pass handler.
pub fn[M] RelationsManager::prepare_for_lookup(
  self : RelationsManager[M],
) -> Unit {
  self.members.nodes.sort_by(compare_tracked_members)
  self.members.ways.sort_by(compare_tracked_members)
  self.prepared = true
}

///|
fn compare_tracked_members(a : TrackedMember, b : TrackedMember) -> Int32 {
  let by_id = a.id.compare(b.id)
  if by_id != 0 {
    return by_id
  }
  let by_relation = a.handle.index.compare(b.handle.index)
  if by_relation != 0 {
    return by_relation
  }
  a.ordinal.compare(b.ordinal)
}

///|
/// Retrieves a tracked way received during the second pass.
pub fn[M] RelationsManager::get_member_way(
  self : RelationsManager[M],
  id : Int64,
) -> Way? {
  self.members.arrived_ways.get(id)
}

///|
/// Returns the buffer where the hooks can write assembled areas.
pub fn[M] RelationsManager::buffer(self : RelationsManager[M]) -> Buffer {
  self.output
}

///|
/// Shares member arrivals with handlers used on other buffers from the same pass.
pub fn[M] RelationsManager::handler(
  self : RelationsManager[M],
) -> RelationsHandler[M] {
  RelationsHandler::{ manager: self, }
}

///|
fn member_lower_bound(entries : Array[TrackedMember], id : Int64) -> Int32 {
  let mut low = 0
  let mut high = entries.length()
  while low < high {
    let middle = low + (high - low) / 2
    if entries[middle].id < id {
      low = middle + 1
    } else {
      high = middle
    }
  }
  low
}

///|
fn[M] RelationsManager::record_arrival(
  self : RelationsManager[M],
  entries : Array[TrackedMember],
  start : Int32,
  id : Int64,
) -> Unit {
  for entry in entries[start:] {
    if entry.id != id {
      break
    }
    if !entry.arrived {
      entry.arrived = true
      let pending = self.relations.entries[entry.handle.index]
      pending.remaining -= 1
      if pending.remaining == 0 {
        self.ready.push(pending.relation)
      }
    }
  }
}

///|
fn[M : RelationsManagerHooks] RelationsManager::complete_ready(
  self : RelationsManager[M],
) -> Unit raise {
  while self.ready_index < self.ready.length() {
    let relation = self.ready[self.ready_index]
    self.ready_index += 1
    self.hooks.complete_relation(relation)
  }
  self.ready.clear()
  self.ready_index = 0
}

///|
pub impl[M : RelationsManagerHooks] Handler for RelationsHandler[M] with fn node(
  self,
  node,
) {
  ignore(self)
  ignore(node)
}

///|
pub impl[M : RelationsManagerHooks] Handler for RelationsHandler[M] with fn way(
  self,
  way,
) {
  let manager = self.manager
  if manager.prepared {
    let entries = manager.members.ways
    let start = member_lower_bound(entries, way.id)
    if start < entries.length() && entries[start].id == way.id {
      if !entries[start].arrived {
        manager.members.arrived_ways[way.id] = way
        manager.record_arrival(entries, start, way.id)
      }
    }
    manager.complete_ready()
  }
  manager.hooks.after_way(way)
}
