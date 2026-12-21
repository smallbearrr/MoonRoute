// MoonRoute infrastructure, no OSRM source.

///|
struct QueryHeapBenchEntry {
  weight : Int32
  index : Int32
}

///|
struct QueryHeapBenchCounts {
  mut array_reads : Int64
  mut heap_writes : Int64
  mut handle_writes : Int64
  mut swaps : Int64
  mut weight_comparisons : Int64
}

///|
struct QueryHeapBench {
  heap : Array[QueryHeapBenchEntry]
  handles : Array[Int32]
  counts : QueryHeapBenchCounts
}

///|
fn query_heap_bench_new(capacity : Int32) -> QueryHeapBench {
  let heap : Array[QueryHeapBenchEntry] = []
  let handles : Array[Int32] = []
  heap.reserve_capacity(capacity)
  handles.reserve_capacity(capacity)
  {
    heap,
    handles,
    counts: {
      array_reads: 0,
      heap_writes: 0,
      handle_writes: 0,
      swaps: 0,
      weight_comparisons: 0,
    },
  }
}

///|
fn QueryHeapBench::read_entry(
  self : QueryHeapBench,
  handle : Int32,
) -> QueryHeapBenchEntry {
  self.counts.array_reads += 1
  self.heap[handle]
}

///|
fn QueryHeapBench::less_entries(
  self : QueryHeapBench,
  left : QueryHeapBenchEntry,
  right : QueryHeapBenchEntry,
  single_compare : Bool,
) -> Bool {
  if single_compare {
    self.counts.weight_comparisons += 1
    let order = left.weight.compare(right.weight)
    order < 0 || (order == 0 && left.index < right.index)
  } else {
    self.counts.weight_comparisons += 1
    if left.weight < right.weight {
      true
    } else {
      self.counts.weight_comparisons += 1
      left.weight == right.weight && left.index < right.index
    }
  }
}

///|
fn QueryHeapBench::less_at(
  self : QueryHeapBench,
  left : Int32,
  right : Int32,
) -> Bool {
  self.less_entries(self.read_entry(left), self.read_entry(right), false)
}

///|
fn QueryHeapBench::write_entry(
  self : QueryHeapBench,
  handle : Int32,
  entry : QueryHeapBenchEntry,
) -> Unit {
  self.heap[handle] = entry
  self.counts.heap_writes += 1
  self.handles[entry.index] = handle
  self.counts.handle_writes += 1
}

///|
fn QueryHeapBench::swap_entries(
  self : QueryHeapBench,
  left : Int32,
  right : Int32,
) -> Unit {
  let left_item = self.read_entry(left)
  let right_item = self.read_entry(right)
  self.heap[left] = right_item
  self.heap[right] = left_item
  self.counts.heap_writes += 2
  self.handles[left_item.index] = right
  self.handles[right_item.index] = left
  self.counts.handle_writes += 2
  self.counts.swaps += 1
}

///|
fn QueryHeapBench::sift_up_baseline(
  self : QueryHeapBench,
  start : Int32,
) -> Unit {
  let mut handle = start
  while handle > 0 {
    let parent = (handle - 1) / 4
    if self.less_at(handle, parent) {
      self.swap_entries(handle, parent)
      handle = parent
    } else {
      break
    }
  }
}

///|
fn QueryHeapBench::sift_up_hole(self : QueryHeapBench, start : Int32) -> Unit {
  let moving = self.read_entry(start)
  let mut handle = start
  while handle > 0 {
    let parent = (handle - 1) / 4
    let parent_entry = self.read_entry(parent)
    if self.less_entries(moving, parent_entry, true) {
      self.write_entry(handle, parent_entry)
      handle = parent
    } else {
      break
    }
  }
  if handle != start {
    self.write_entry(handle, moving)
  }
}

///|
fn QueryHeapBench::sift_down_baseline(
  self : QueryHeapBench,
  start : Int32,
) -> Unit {
  let mut handle = start
  let mut done = false
  while !done {
    let first = handle * 4 + 1
    if first >= self.heap.length() {
      done = true
    } else {
      let end = (first + 4).min(self.heap.length())
      let mut best = first
      let mut child = first + 1
      while child < end {
        if self.less_at(child, best) {
          best = child
        }
        child += 1
      }
      if self.less_at(best, handle) {
        self.swap_entries(handle, best)
        handle = best
      } else {
        done = true
      }
    }
  }
}

///|
fn QueryHeapBench::sift_down_hole(
  self : QueryHeapBench,
  start : Int32,
  moving : QueryHeapBenchEntry,
  write_at_start : Bool,
) -> Unit {
  let mut handle = start
  let mut done = false
  while !done {
    let first = handle * 4 + 1
    if first >= self.heap.length() {
      done = true
    } else {
      let end = (first + 4).min(self.heap.length())
      let mut best = self.read_entry(first)
      let mut best_handle = first
      let mut child = first + 1
      while child < end {
        let child_entry = self.read_entry(child)
        if self.less_entries(child_entry, best, true) {
          best = child_entry
          best_handle = child
        }
        child += 1
      }
      if self.less_entries(best, moving, true) {
        self.write_entry(handle, best)
        handle = best_handle
      } else {
        done = true
      }
    }
  }
  if handle != start || write_at_start {
    self.write_entry(handle, moving)
  }
}

///|
fn QueryHeapBench::insert(
  self : QueryHeapBench,
  slot : Int32,
  weight : Int32,
  hole : Bool,
) -> Unit {
  let handle = self.heap.length()
  self.heap.push({ weight, index: slot, })
  self.handles.push(handle)
  self.counts.heap_writes += 1
  self.counts.handle_writes += 1
  if hole {
    self.sift_up_hole(handle)
  } else {
    self.sift_up_baseline(handle)
  }
}

///|
fn QueryHeapBench::decrease(
  self : QueryHeapBench,
  slot : Int32,
  weight : Int32,
  hole : Bool,
) -> Unit {
  self.counts.array_reads += 1
  let handle = self.handles[slot]
  self.heap[handle] = { weight, index: slot, }
  self.counts.heap_writes += 1
  if hole {
    self.sift_up_hole(handle)
  } else {
    self.sift_up_baseline(handle)
  }
}

///|
fn QueryHeapBench::pop_min(self : QueryHeapBench, hole : Bool) -> Int32 {
  let minimum = self.read_entry(0)
  self.handles[minimum.index] = -1
  self.counts.handle_writes += 1
  let last_handle = self.heap.length() - 1
  let last = self.read_entry(last_handle)
  self.heap.truncate(last_handle)
  if last_handle > 0 {
    if hole {
      self.sift_down_hole(0, last, true)
    } else {
      self.heap[0] = last
      self.counts.heap_writes += 1
      self.handles[last.index] = 0
      self.counts.handle_writes += 1
      self.sift_down_baseline(0)
    }
  }
  minimum.index
}

///|
fn run_query_heap_bench_model(
  count : Int32,
  tie_count : Int32,
  hole : Bool,
) -> (UInt32, QueryHeapBenchCounts) {
  let heap = query_heap_bench_new(count)
  let mut fingerprint = 0U
  for slot in 0..<count {
    heap.insert(slot, slot % tie_count, hole)
  }
  for slot in 0..<count {
    if slot % 4 == 0 {
      heap.decrease(slot, slot % tie_count - tie_count, hole)
    }
  }
  while heap.heap.length() > 0 {
    fingerprint = fingerprint * 31U + heap.pop_min(hole).reinterpret_as_uint()
  }
  (fingerprint, heap.counts)
}

///|
fn run_query_heap_actual(count : Int32, tie_count : Int32) -> UInt32 {
  let heap : @ds.QueryHeap[Int32, @base.EdgeWeight, Unit] = @ds.QueryHeap::new(
    count,
  )
  for slot in 0..<count {
    heap.insert(slot, @base.to_alias(slot % tie_count), ())
  }
  for slot in 0..<count {
    if slot % 4 == 0 {
      heap.decrease_key_at(slot, @base.to_alias(slot % tie_count - tie_count))
    }
  }
  let mut fingerprint = 0U
  while !heap.empty() {
    fingerprint = fingerprint * 31U + heap.delete_min().reinterpret_as_uint()
  }
  fingerprint
}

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

///|
test "query heap size and tie-density benchmark" {
  for count in [256, 2048] {
    for tie_count in [8, 256] {
      let (baseline_fingerprint, baseline_counts) = run_query_heap_bench_model(
        count, tie_count, false,
      )
      let (hole_fingerprint, hole_counts) = run_query_heap_bench_model(
        count, tie_count, true,
      )
      let actual_fingerprint = run_query_heap_actual(count, tie_count)
      assert_eq(baseline_fingerprint, hole_fingerprint)
      assert_eq(hole_fingerprint, actual_fingerprint)
      let baseline_us : Array[Double] = []
      let hole_us : Array[Double] = []
      let actual_us : Array[Double] = []
      for sample in 0..<6 {
        let baseline_start = @bench.monotonic_clock_start()
        let _ = run_query_heap_bench_model(count, tie_count, false)
        let baseline_elapsed = @bench.monotonic_clock_end(baseline_start)
        let hole_start = @bench.monotonic_clock_start()
        let _ = run_query_heap_bench_model(count, tie_count, true)
        let hole_elapsed = @bench.monotonic_clock_end(hole_start)
        let actual_start = @bench.monotonic_clock_start()
        let _ = run_query_heap_actual(count, tie_count)
        let actual_elapsed = @bench.monotonic_clock_end(actual_start)
        if sample > 0 {
          baseline_us.push(baseline_elapsed)
          hole_us.push(hole_elapsed)
          actual_us.push(actual_elapsed)
        }
      }
      baseline_us.sort()
      hole_us.sort()
      actual_us.sort()
      println(
        "heap count \{count}, key bands \{tie_count}, baseline median \{baseline_us[2]} us, hole median \{hole_us[2]} us, QueryHeap median \{actual_us[2]} us per insert/decrease/pop workload; fingerprint \{actual_fingerprint}",
      )
      println(
        "baseline counts reads \{baseline_counts.array_reads}, swaps \{baseline_counts.swaps}, weight comparisons \{baseline_counts.weight_comparisons}, heap writes \{baseline_counts.heap_writes}, handle writes \{baseline_counts.handle_writes}; hole counts reads \{hole_counts.array_reads}, swaps \{hole_counts.swaps}, weight comparisons \{hole_counts.weight_comparisons}, heap writes \{hole_counts.heap_writes}, handle writes \{hole_counts.handle_writes}; model arrays 2 x \{count} slots, allocation bytes/PSS unavailable",
      )
    }
  }
}
