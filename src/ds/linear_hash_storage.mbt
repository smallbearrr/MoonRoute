// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/linear_hash_storage.hpp

///|
pub struct LinearHashStorage[K, V] {
  timestamps : FixedArray[UInt32]
  keys : @builtin.UninitializedArray[K]
  values : @builtin.UninitializedArray[V]
  mask : Int32
  missing : V
  mut timestamp : UInt32
}

///|
pub fn[K, V] LinearHashStorage::new(
  size : Int32,
  missing : V,
) -> LinearHashStorage[K, V] {
  {
    timestamps: FixedArray::make(size, 0xffffffffU),
    keys: @builtin.UninitializedArray::make(size),
    values: @builtin.UninitializedArray::make(size),
    mask: size - 1,
    missing,
    timestamp: 0,
  }
}

///|
fn[K : Eq + Hash, V] LinearHashStorage::probe(
  self : LinearHashStorage[K, V],
  key : K,
) -> Int32 {
  let start = Hash::hash(key) & self.mask
  for offset in 0..<self.keys.length() {
    let index = (start + offset) & self.mask
    if self.timestamps[index] != self.timestamp || self.keys[index] == key {
      return index
    }
  }
  -1
}

///|
pub fn[K : Eq + Hash, V] LinearHashStorage::contains(
  self : LinearHashStorage[K, V],
  key : K,
) -> Bool {
  let index = self.probe(key)
  index >= 0 && self.timestamps[index] == self.timestamp
}

///|
pub fn[K : Eq + Hash, V] LinearHashStorage::peek_index(
  self : LinearHashStorage[K, V],
  key : K,
) -> V {
  let index = self.probe(key)
  if index >= 0 && self.timestamps[index] == self.timestamp {
    self.values[index]
  } else {
    self.missing
  }
}

///|
/// Returns the value slot for a key, or -1 when the table has no free slot.
pub fn[K : Eq + Hash, V] LinearHashStorage::get_or_insert(
  self : LinearHashStorage[K, V],
  key : K,
) -> Int32 {
  let index = self.probe(key)
  if index < 0 {
    -1
  } else {
    if self.timestamps[index] != self.timestamp {
      self.timestamps[index] = self.timestamp
      self.keys[index] = key
      self.values[index] = self.missing
    }
    index
  }
}

///|
#alias("_[_]")
pub fn[K : Eq + Hash, V] LinearHashStorage::at(
  self : LinearHashStorage[K, V],
  key : K,
) -> V {
  let index = self.get_or_insert(key)
  if index < 0 {
    self.missing
  } else {
    self.values[index]
  }
}

///|
#alias("_[_]=_")
pub fn[K : Eq + Hash, V] LinearHashStorage::set(
  self : LinearHashStorage[K, V],
  key : K,
  value : V,
) -> Unit {
  let index = self.get_or_insert(key)
  if index >= 0 {
    self.values[index] = value
  }
}

///|
pub fn[K, V] LinearHashStorage::clear(self : LinearHashStorage[K, V]) -> Unit {
  self.timestamp += 1U
  if self.timestamp == 0xffffffffU {
    self.timestamps.fill(0xffffffffU)
    self.timestamp = 0U
  }
}
