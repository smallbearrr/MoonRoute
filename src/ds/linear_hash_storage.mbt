// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/linear_hash_storage.hpp

///|
pub struct LinearHashCell[K, V] {
  timestamp : UInt32
  key : K
  value : Ref[V]
}

///|
pub struct LinearHashStorage[K, V] {
  cells : FixedArray[LinearHashCell[K, V]?]
  mask : Int32
  missing : V
  mut timestamp : UInt32
}

///|
/// Creates storage with a positive power-of-two capacity and the value used
/// for missing keys and newly inserted cells.
pub fn[K, V] LinearHashStorage::new(
  size : Int32,
  missing : V,
) -> LinearHashStorage[K, V] {
  {
    cells: FixedArray::make(size, None),
    mask: size - 1,
    missing,
    timestamp: 0,
  }
}

///|
fn[K : Eq + Hash, V] LinearHashStorage::probe(
  self : LinearHashStorage[K, V],
  key : K,
) -> (Int32, Ref[V]?)? {
  let start = Hash::hash(key) & self.mask
  for offset in 0..<self.cells.length() {
    let index = (start + offset) & self.mask
    match self.cells[index] {
      Some(cell) if cell.timestamp == self.timestamp =>
        if cell.key == key {
          return Some((index, Some(cell.value)))
        }
      _ => return Some((index, None))
    }
  }
  None
}

///|
pub fn[K : Eq + Hash, V] LinearHashStorage::contains(
  self : LinearHashStorage[K, V],
  key : K,
) -> Bool {
  self.probe(key) is Some((_, Some(_)))
}

///|
pub fn[K : Eq + Hash, V] LinearHashStorage::peek_index(
  self : LinearHashStorage[K, V],
  key : K,
) -> V {
  match self.probe(key) {
    Some((_, Some(value))) => value.val
    _ => self.missing
  }
}

///|
/// Returns the value slot for a key, allocating it if space is available.
pub fn[K : Eq + Hash, V] LinearHashStorage::get_or_insert(
  self : LinearHashStorage[K, V],
  key : K,
) -> Ref[V]? {
  match self.probe(key) {
    Some((_, Some(value))) => Some(value)
    Some((index, None)) => {
      let value = Ref(self.missing)
      self.cells[index] = Some({ timestamp: self.timestamp, key, value, })
      Some(value)
    }
    None => None
  }
}

///|
#alias("_[_]")
pub fn[K : Eq + Hash, V] LinearHashStorage::at(
  self : LinearHashStorage[K, V],
  key : K,
) -> V {
  match self.get_or_insert(key) {
    Some(value) => value.val
    None => self.missing
  }
}

///|
#alias("_[_]=_")
pub fn[K : Eq + Hash, V] LinearHashStorage::set(
  self : LinearHashStorage[K, V],
  key : K,
  value : V,
) -> Unit {
  match self.get_or_insert(key) {
    Some(slot) => slot.val = value
    None => ()
  }
}

///|
pub fn[K, V] LinearHashStorage::clear(self : LinearHashStorage[K, V]) -> Unit {
  self.timestamp += 1
  if self.timestamp == 0xffffffff {
    for index in 0..<self.cells.length() {
      self.cells[index] = None
    }
    self.timestamp = 0
  }
}
