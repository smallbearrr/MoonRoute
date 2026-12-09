// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/browse_resistant_cache.hpp

///|
pub struct CacheEntry[K, V] {
  key : K
  value : V
  cost : Int32
}

///|
pub struct BrowseResistantCache[K, V] {
  l1_budget : Int32
  l2_budget : Int32
  cost_fn : (V) -> Int32
  l1 : Array[CacheEntry[K, V]]
  l2 : Array[CacheEntry[K, V]]
  mut l1_used : Int32
  mut l2_used : Int32
}

///|
pub fn[K : Eq, V] BrowseResistantCache::new(
  l1_budget_bytes : Int32,
  l2_budget_bytes : Int32,
  cost_fn : (V) -> Int32,
) -> BrowseResistantCache[K, V] {
  {
    l1_budget: l1_budget_bytes,
    l2_budget: l2_budget_bytes,
    cost_fn,
    l1: [],
    l2: [],
    l1_used: 0,
    l2_used: 0,
  }
}

///|
fn[K : Eq, V] find_cache_entry(
  entries : Array[CacheEntry[K, V]],
  key : K,
) -> Int32? {
  for index, entry in entries {
    if entry.key == key {
      return Some(index)
    }
  }
  None
}

///|
fn[K : Eq, V] remove_cache_entry(
  entries : Array[CacheEntry[K, V]],
  index : Int32,
) -> CacheEntry[K, V] {
  let entry = entries[index]
  let _ = entries.remove(index)
  entry
}

///|
fn[K, V] prepend_cache_entry(
  entries : Array[CacheEntry[K, V]],
  entry : CacheEntry[K, V],
) -> Unit {
  entries.insert(0, entry)
}

///|
fn[K : Eq, V] BrowseResistantCache::evict_l1(
  self : BrowseResistantCache[K, V],
) -> Unit {
  while self.l1_used > self.l1_budget && !self.l1.is_empty() {
    let entry = self.l1.pop().unwrap()
    self.l1_used -= entry.cost
  }
}

///|
fn[K : Eq, V] BrowseResistantCache::promote(
  self : BrowseResistantCache[K, V],
  index : Int32,
) -> Unit {
  let entry = remove_cache_entry(self.l1, index)
  self.l1_used -= entry.cost
  prepend_cache_entry(self.l2, entry)
  self.l2_used += entry.cost
  while self.l2_used > self.l2_budget && !self.l2.is_empty() {
    let demoted = self.l2.pop().unwrap()
    self.l2_used -= demoted.cost
    prepend_cache_entry(self.l1, demoted)
    self.l1_used += demoted.cost
  }
  self.evict_l1()
}

///|
pub fn[K : Eq, V] BrowseResistantCache::get(
  self : BrowseResistantCache[K, V],
  key : K,
) -> V? {
  match find_cache_entry(self.l2, key) {
    Some(index) => {
      let entry = remove_cache_entry(self.l2, index)
      prepend_cache_entry(self.l2, entry)
      Some(entry.value)
    }
    None =>
      match find_cache_entry(self.l1, key) {
        Some(index) => {
          self.promote(index)
          match find_cache_entry(self.l2, key) {
            Some(l2_index) => Some(self.l2[l2_index].value)
            None =>
              match find_cache_entry(self.l1, key) {
                Some(l1_index) => Some(self.l1[l1_index].value)
                None => None
              }
          }
        }
        None => None
      }
  }
}

///|
pub fn[K : Eq, V] BrowseResistantCache::insert(
  self : BrowseResistantCache[K, V],
  key : K,
  value : V,
) -> Unit {
  match find_cache_entry(self.l2, key) {
    Some(index) => {
      let old = remove_cache_entry(self.l2, index)
      self.l2_used -= old.cost
    }
    None =>
      match find_cache_entry(self.l1, key) {
        Some(index) => {
          let old = remove_cache_entry(self.l1, index)
          self.l1_used -= old.cost
        }
        None => ()
      }
  }
  let cost = (self.cost_fn)(value)
  prepend_cache_entry(self.l1, { key, value, cost, })
  self.l1_used += cost
  self.evict_l1()
}

///|
pub fn[K : Eq, V] BrowseResistantCache::clear(
  self : BrowseResistantCache[K, V],
) -> Unit {
  self.l1.clear()
  self.l2.clear()
  self.l1_used = 0
  self.l2_used = 0
}

///|
pub fn[K : Eq, V] BrowseResistantCache::l1_size(
  self : BrowseResistantCache[K, V],
) -> Int32 {
  self.l1.length()
}

///|
pub fn[K : Eq, V] BrowseResistantCache::l2_size(
  self : BrowseResistantCache[K, V],
) -> Int32 {
  self.l2.length()
}

///|
pub fn[K : Eq, V] BrowseResistantCache::size(
  self : BrowseResistantCache[K, V],
) -> Int32 {
  self.l1_size() + self.l2_size()
}

///|
pub fn[K : Eq, V] BrowseResistantCache::l1_memory_used(
  self : BrowseResistantCache[K, V],
) -> Int32 {
  self.l1_used
}

///|
pub fn[K : Eq, V] BrowseResistantCache::l2_memory_used(
  self : BrowseResistantCache[K, V],
) -> Int32 {
  self.l2_used
}
