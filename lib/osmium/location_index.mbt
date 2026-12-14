// MoonRoute infrastructure, no OSRM source.

///|
pub struct LocationIndex {
  priv ids : Array[Int64]
  priv locations : Array[Location]
  // Writes below the sorted tail are merged before the next batch of lookups.
  priv pending : Array[(Int64, Location)]
}

///|
pub fn LocationIndex::new() -> LocationIndex {
  { ids: [], locations: [], pending: [], }
}

///|
pub fn LocationIndex::set(
  self : LocationIndex,
  id : Int64,
  location : Location,
) -> Unit {
  let count = self.ids.length()
  if count > 0 {
    let last_id = self.ids[count - 1]
    if id == last_id {
      self.locations[count - 1] = location
      return
    }
    if id < last_id {
      self.pending.push((id, location))
      return
    }
  }
  self.ids.push(id)
  self.locations.push(location)
}

///|
fn LocationIndex::prepare_for_lookup(self : LocationIndex) -> Unit {
  if self.pending.is_empty() {
    return
  }
  // Equal IDs stay in input order. Merging from the back selects the last
  // position for each ID before discarding any earlier positions.
  let updates = self.pending.mut_view()
  updates.stable_sort_by(fn(a, b) { a.0.compare(b.0) })
  let base_count = self.ids.length()
  let max_count = base_count + self.pending.length()
  for _ in base_count..<max_count {
    self.ids.push(0L)
    self.locations.push(updates[0].1)
  }
  let mut base = base_count - 1
  let mut update = self.pending.length() - 1
  let mut next = max_count
  while update >= 0 {
    next -= 1
    let (id, location) = updates[update]
    if base >= 0 && self.ids[base] > id {
      self.ids[next] = self.ids[base]
      self.locations[next] = self.locations[base]
      base -= 1
    } else {
      if base >= 0 && self.ids[base] == id {
        base -= 1
      }
      self.ids[next] = id
      self.locations[next] = location
      update -= 1
      while update >= 0 && updates[update].0 == id {
        update -= 1
      }
    }
  }
  let duplicates = next - (base + 1)
  if duplicates > 0 {
    for index in next..<max_count {
      self.ids[index - duplicates] = self.ids[index]
      self.locations[index - duplicates] = self.locations[index]
    }
    self.ids.truncate(max_count - duplicates)
    self.locations.truncate(max_count - duplicates)
  }
  self.pending.clear()
  self.pending.shrink_to_fit()
}

///|
fn LocationIndex::find(self : LocationIndex, id : Int64) -> Location? {
  match self.ids.binary_search_by(candidate => candidate.compare(id)) {
    Ok(index) => Some(self.locations[index])
    Err(_) => None
  }
}

///|
pub fn LocationIndex::get(
  self : LocationIndex,
  id : Int64,
) -> Location raise NotFound {
  self.prepare_for_lookup()
  match self.find(id) {
    Some(location) => location
    None => raise NotFound::NotFound("node location not found")
  }
}

///|
pub fn LocationIndex::get_noexcept(
  self : LocationIndex,
  id : Int64,
) -> Location {
  self.prepare_for_lookup()
  self.find(id).unwrap_or_else(Location::undefined)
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
  self.index.prepare_for_lookup()
  for node_ref in way.nodes {
    let location = match self.index.find(node_ref.ref) {
      Some(location) => location
      None if self.ignore_missing => Location::undefined()
      None => raise NotFound::NotFound("node location not found")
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
