// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/search_engine_data.hpp, include/util/query_heap.hpp

///|
// At most 1024 page pointers per heap. One presence word covers a page.
const MLD_DIRECT_LIMIT = 65536

///|
// Bound the retained linear table and the temporary copy during a resize.
const MLD_LINEAR_LIMIT = 65536

///|
priv struct MLDIndexPage {
  mut number : Int32
  mut present : UInt64
  slots : FixedArray[Int32]
}

///|
/// Paged node-to-slot lookup shared by the routing and table queues.
pub struct MLDIndex {
  priv direct_limit : UInt32
  priv directory : FixedArray[MLDIndexPage?]
  priv pages : Array[MLDIndexPage]
  priv mut used_pages : Int32
  priv mut sparse : @ds.LinearHashStorage[UInt32, Int32]
  priv mut sparse_size : Int32
  priv mut overflow : Map[UInt32, Int32]?
}

///|
pub fn MLDIndex::new(nodes : Int32, boundary : Int32) -> MLDIndex {
  // The initial graph is a sizing hint. All other IDs, including those
  // from a subsequent graph with a different boundary, have a sparse path.
  let limit = boundary.min(nodes).clamp(min=0, max=MLD_DIRECT_LIMIT)
  {
    direct_limit: limit.reinterpret_as_uint(),
    directory: FixedArray::make((limit + 63) >> 6, None),
    pages: [],
    used_pages: 0,
    sparse: @ds.LinearHashStorage::new(32, -1),
    sparse_size: 0,
    overflow: None,
  }
}

///|
/// Returns the most recent insertion slot, or -1 for an absent node.
pub fn MLDIndex::peek_index(self : MLDIndex, node : UInt32) -> Int32 {
  if node < self.direct_limit {
    let id = node.reinterpret_as_int()
    let offset = id & 63
    match self.directory[id >> 6] {
      Some(page) if (page.present & (1UL << offset)) != 0UL =>
        page.slots[offset]
      _ => -1
    }
  } else {
    let index = self.sparse.peek_index(node)
    if index < 0 && self.overflow is Some(extra) {
      extra.get(node).unwrap_or(-1)
    } else {
      index
    }
  }
}

///|
fn MLDIndex::acquire_page(self : MLDIndex, number : Int32) -> MLDIndexPage {
  if self.used_pages == self.pages.length() {
    self.pages.push({ number, present: 0UL, slots: FixedArray::make(64, 0), })
  }
  let page = self.pages[self.used_pages]
  self.used_pages += 1
  page.number = number
  page.present = 0UL
  self.directory[number] = Some(page)
  page
}

///|
fn MLDIndex::grow_sparse(self : MLDIndex) -> Unit {
  let old = self.sparse
  let larger = @ds.LinearHashStorage::new(old.timestamps.length() * 2, -1)
  for i in 0..<old.timestamps.length() {
    if old.timestamps[i] == old.timestamp {
      larger[old.keys[i]] = old.values[i]
    }
  }
  self.sparse = larger
}

///|
/// Records a nonnegative insertion slot.
pub fn MLDIndex::set(self : MLDIndex, node : UInt32, index : Int32) -> Unit {
  if node < self.direct_limit {
    let id = node.reinterpret_as_int()
    let number = id >> 6
    let page = match self.directory[number] {
      Some(page) => page
      None => self.acquire_page(number)
    }
    let offset = id & 63
    page.slots[offset] = index
    page.present = page.present | (1UL << offset)
    return
  }
  // Keep at least 3/8 of the slots empty for unsuccessful probes. At the
  // cap existing keys stay in place and new ones spill to a growable map.
  let capacity = self.sparse.timestamps.length()
  if self.sparse_size >= capacity * 5 / 8 {
    if capacity < MLD_LINEAR_LIMIT {
      self.grow_sparse()
    } else if !self.sparse.contains(node) {
      let extra = match self.overflow {
        Some(extra) => extra
        None => {
          let extra = Map([])
          self.overflow = Some(extra)
          extra
        }
      }
      extra[node] = index
      return
    }
  }
  // Heap slots are nonnegative, so the initial missing value identifies
  // a new key without a second probe. The load bound guarantees a free slot.
  let slot = self.sparse.get_or_insert(node)
  if self.sparse.values[slot] == -1 {
    self.sparse_size += 1
  }
  self.sparse.values[slot] = index
}

///|
pub fn MLDIndex::clear(self : MLDIndex) -> Unit {
  // Reassign pages on demand so searches in disjoint regions only retain
  // the maximum number of pages touched by any one search.
  for i in 0..<self.used_pages {
    self.directory[self.pages[i].number] = None
  }
  self.used_pages = 0
  self.sparse.clear()
  self.sparse_size = 0
  self.overflow = None
}

///|
fn MLDIndex::as_index_storage(
  self : MLDIndex,
) -> @ds.QueryHeapIndexStorage[UInt32] {
  {
    peek_index: node => self.peek_index(node),
    set: (node, index) => self.set(node, index),
    clear: () => self.clear(),
  }
}
