// MoonRoute infrastructure, no OSRM source.

///|
test "hash-indexed query heap benchmark" {
  let count = 6144
  let storage : @ds.LinearHashStorage[UInt32, Int32] = @ds.LinearHashStorage::new(
    8192, -1,
  )
  let heap : @ds.QueryHeap[UInt32, @base.EdgeWeight, Bool] = @ds.QueryHeap::new_with_index_storage({
      peek_index: node => storage.peek_index(node),
      set: (node, index) => storage.set(node, index),
      clear: () => storage.clear(),
    },
  )
  let mut fingerprint = 0U
  let elapsed_us : Array[Double] = []
  for sample in 0..<8 {
    let start = @bench.monotonic_clock_start()
    for round in 0..<32 {
      heap.clear()
      for index in 0..<count {
        let node = (
            index.reinterpret_as_uint() + round.reinterpret_as_uint() * 8192U
          ) *
          2654435761U
        heap.insert(node, @base.to_alias(index % 256), index % 2 == 0)
      }
      for index in 0..<count {
        let node = (
            index.reinterpret_as_uint() + round.reinterpret_as_uint() * 8192U
          ) *
          2654435761U
        heap.decrease_key(node, @base.to_alias(index % 128 - 128))
      }
      while !heap.empty() {
        fingerprint = fingerprint * 31U + heap.delete_min()
      }
    }
    let elapsed = @bench.monotonic_clock_end(start)
    if sample > 0 {
      elapsed_us.push(elapsed)
    }
  }
  elapsed_us.sort()
  println(
    "hash-indexed heap median: \{elapsed_us[3]} us; fingerprint: \{fingerprint}",
  )
}
