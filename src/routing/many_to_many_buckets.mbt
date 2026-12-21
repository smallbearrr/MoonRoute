// MoonRoute infrastructure, no OSRM source.

///|
// Only occupied slots have a nonzero end. This leaves every node ID usable.
#valtype
priv struct BucketSlot {
  node : @base.NodeID
  first : Int32
  last : Int32
}

///|
priv struct MLDBucketIndex {
  mut slots : FixedArray[BucketSlot]
}

///|
fn bucket_slots(size : Int32) -> FixedArray[BucketSlot] {
  FixedArray::make(size, { node: 0, first: 0, last: 0, })
}

///|
#inline
fn bucket_slot(slots : FixedArray[BucketSlot], node : @base.NodeID) -> Int32 {
  let mask = slots.length() - 1
  // Use the high bits so regularly spaced nodes do not share a home slot.
  let start = ((node * 0x9e3779b9U) >> mask.clz()).reinterpret_as_int()
  for i = start {
    let slot = slots[i]
    if slot.last == 0 || slot.node == node {
      break i
    }
    continue (i + 1) & mask
  }
}

///|
// Grow only on a new key. At most three quarters of the slots are occupied.
fn count_table_buckets(buckets : Array[TableBucket]) -> FixedArray[BucketSlot] {
  let mut slots = bucket_slots(16)
  let mut used = 0
  for bucket in buckets {
    let node = bucket.node
    let mut i = bucket_slot(slots, node)
    let count = slots[i].last
    if count == 0 {
      if used == slots.length() - slots.length() / 4 {
        let larger = bucket_slots(slots.length() * 2)
        for slot in slots {
          if slot.last != 0 {
            larger[bucket_slot(larger, slot.node)] = slot
          }
        }
        slots = larger
        i = bucket_slot(slots, node)
      }
      used += 1
    }
    slots[i] = { node, first: 0, last: count + 1, }
  }
  slots
}

///|
impl MLDBucketLayout for MLDBucketIndex with fn prepare(self, buckets) {
  let slots = count_table_buckets(buckets)
  let mut end = 0
  for i, slot in slots {
    if slot.last != 0 {
      slots[i] = { ..slot, first: end, last: end + slot.last, }
      end += slot.last
    }
  }

  // Scatter in place. Each first is the next free position in its range.
  // Follow displaced records until one belongs to the current hole. Once
  // closed, a range cannot receive another record, so restore its start
  // from the previous end. No second bucket buffer or cursor array is needed.
  let mut begin = 0
  for i, slot in slots {
    if slot.last == 0 {
      continue
    }
    for hole in slot.first..<slot.last {
      let mut bucket = buckets[hole]
      while bucket.node != slot.node {
        let j = bucket_slot(slots, bucket.node)
        let dest = slots[j]
        let displaced = buckets[dest.first]
        buckets[dest.first] = bucket
        slots[j] = { ..dest, first: dest.first + 1, }
        bucket = displaced
      }
      buckets[hole] = bucket
    }
    slots[i] = { ..slot, first: begin, }
    begin = slot.last
  }
  self.slots = slots
}

///|
#inline
impl MLDBucketLayout for MLDBucketIndex with fn lookup(self, _, node, _) {
  let slots = self.slots
  let slot = slots[bucket_slot(slots, node)]
  { first: slot.first, last: slot.last, }
}

///|
#inline
impl MLDBucketLayout for MLDBucketIndex with fn matches(_, _, _) {
  true
}
