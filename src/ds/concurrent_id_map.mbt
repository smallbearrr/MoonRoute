// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/concurrent_id_map.hpp

///|
pub struct ConcurrentIDMap[K] {
  data : Map[K, UInt32]
  mut next_id : UInt32
}

///|
pub fn[K : Eq + Hash] ConcurrentIDMap::new() -> ConcurrentIDMap[K] {
  { data: {}, next_id: 0, }
}

///|
pub fn[K : Eq + Hash] ConcurrentIDMap::concurrent_find_or_add(
  self : ConcurrentIDMap[K],
  key : K,
) -> UInt32 {
  // Async tasks share one thread, so this map does not need locks.
  match self.data.get(key) {
    Some(id) => id
    None => {
      let id = self.next_id
      self.data[key] = id
      self.next_id += 1
      id
    }
  }
}
