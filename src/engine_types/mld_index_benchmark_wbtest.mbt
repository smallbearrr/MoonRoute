// MoonRoute infrastructure, no OSRM source.

///|
// Replay calls from a real heap against both indices outside the timed runs.
// The mirror exposes page and linear-table occupancy without production counters.
priv struct MLDIndexProbe {
  index : MLDIndex
  map : @ds.UnorderedMapStorage[UInt32]
  mut reads : Int32
  mut writes : Int32
  mut direct : Int32
  mut buckets : Int32
  mut rehashed : Int32
  mut mismatches : Int32
}

///|
fn MLDIndexProbe::record(self : MLDIndexProbe, node : UInt32) -> Unit {
  if node < self.index.direct_limit {
    self.direct += 1
    return
  }
  // Count the occupied run up to and including the matching or empty slot.
  let table = self.index.sparse
  let mut pos = Hash::hash(node) & table.mask
  self.buckets += 1
  while table.timestamps[pos] == table.timestamp && table.keys[pos] != node {
    pos = (pos + 1) & table.mask
    self.buckets += 1
  }
}

///|
fn MLDIndexProbe::wrap(
  self : MLDIndexProbe,
  actual : @ds.QueryHeapIndexStorage[UInt32],
) -> @ds.QueryHeapIndexStorage[UInt32] {
  {
    peek_index: node => {
      self.reads += 1
      self.record(node)
      let result = (actual.peek_index)(node)
      let expected = self.map.peek_index(node)
      if result != expected || self.index.peek_index(node) != expected {
        self.mismatches += 1
      }
      result
    },
    set: (node, slot) => {
      self.writes += 1
      (actual.set)(node, slot)
      self.map.set(node, slot)
      let before = self.index.sparse.mask
      self.index.set(node, slot)
      let table = self.index.sparse
      if before != table.mask {
        // Linear insertion never moves existing keys. Each displacement plus
        // one gives the exact cost of placing that key in the new table.
        for i in 0..<table.timestamps.length() {
          if table.timestamps[i] == table.timestamp && table.keys[i] != node {
            self.rehashed += 1
            self.record(table.keys[i])
          }
        }
      }
      self.record(node)
    },
    clear: () => {
      (actual.clear)()
      self.index.clear()
      self.map.clear()
    },
  }
}

///|
priv struct MLDTrace {
  name : String
  boundary : Int32
  count : Int32
  rounds : Int32
  sparse_every : Int32
}

///|
fn MLDTrace::node(self : MLDTrace, i : Int32, round : Int32) -> UInt32 {
  if i % self.sparse_every == 0 {
    // Widely separated IDs near the end of a large graph, varying per clear.
    let spread = (i + round * 8192).reinterpret_as_uint() * 65537U
    0x7ffffffeU - (spread & 0x3fffffffU)
  } else {
    ((i * 37 + round * 64) % self.boundary).reinterpret_as_uint()
  }
}

///|
fn[D] MLDTrace::run(
  self : MLDTrace,
  heaps : Array[@ds.QueryHeap[UInt32, @base.EdgeWeight, D]],
  payload : (UInt32) -> D,
  metric : (D) -> UInt32,
) -> UInt64 {
  let mut sum = 0UL
  for round in 0..<self.rounds {
    for heap in heaps {
      heap.clear()
    }
    for i in 0..<self.count {
      for side, heap in heaps {
        let node = self.node(i, round + side)
        if !heap.was_inserted(node) {
          heap.insert(node, @base.to_alias(16 + i % 32), payload(node))
        }
        // Revisit earlier neighbors and improve a subset of tentative keys.
        for step in 1..<=4 {
          let neighbor = self.node(
            (i + self.count - step) % self.count,
            round + side,
          )
          let slot = heap.index_if_was_inserted(neighbor)
          if slot >= 0 {
            let weight = heap.weight_at(slot).value()
            if weight > 16 && (i + step) % 7 == 0 {
              heap.decrease_key_at(slot, @base.to_alias(weight - 5))
            }
            sum = sum * 31UL + weight.to_uint64()
          }
        }
      }
    }
    while !heaps[0].empty() {
      for side, heap in heaps {
        let slot = heap.delete_min_index()
        let node = heap.node_at(slot)
        let other = heaps[heaps.length() - 1 - side]
        let meeting = other.index_if_was_inserted(node)
        if meeting >= 0 && other.was_removed_at(meeting) {
          sum = sum * 31UL + other.weight_at(meeting).value().to_uint64()
        }
        sum = sum * 31UL + node.to_uint64()
        sum = sum * 31UL + metric(heap.get_data(node)).to_uint64()
      }
    }
  }
  sum
}

///|
fn[D] MLDTrace::compare(
  self : MLDTrace,
  heaps : Array[@ds.QueryHeap[UInt32, @base.EdgeWeight, D]],
  payload : (UInt32) -> D,
  metric : (D) -> UInt32,
) -> Unit raise {
  let baseline : Array[@ds.QueryHeap[UInt32, @base.EdgeWeight, D]] = heaps.map(_ => {
    map_heap()
  })
  let probes : Array[MLDIndexProbe] = []
  let observed = heaps.map(heap => {
    let probe : MLDIndexProbe = {
      index: MLDIndex::new(0x7fffffff, self.boundary),
      map: @ds.UnorderedMapStorage::new(0),
      reads: 0,
      writes: 0,
      direct: 0,
      buckets: 0,
      rehashed: 0,
      mismatches: 0,
    }
    probes.push(probe)
    @ds.QueryHeap::new_with_index_storage(probe.wrap(heap.indices))
  })
  let expected = self.run(baseline, payload, metric)
  assert_eq(self.run(observed, payload, metric), expected)
  assert_eq(self.run(heaps, payload, metric), expected)
  for side, probe in probes {
    assert_eq(probe.mismatches, 0)
    let index = probe.index
    let mut occupied = 0
    for i in 0..<index.used_pages {
      occupied += index.pages[i].present.popcnt()
    }
    assert_true(index.overflow is None)
    assert_eq(occupied + index.sparse_size, self.count)
    assert_eq(probe.map.positions.length(), self.count)
    let hashes = probe.reads + probe.writes - probe.direct + probe.rehashed
    if self.sparse_every > 1 {
      assert_true(hashes < probe.reads + probe.writes)
    }
    println(
      "MLD \{self.name} side \{side} Map reads/writes \{probe.reads}/\{probe.writes}, direct \{probe.direct}, linear hashes \{hashes} incl \{probe.rehashed} reinsertions, buckets \{probe.buckets}, directory \{index.directory.length()}, pages used/allocated \{index.used_pages}/\{index.pages.length()}, direct occupied \{occupied}, sparse occupied/capacity \{index.sparse_size}/\{index.sparse.timestamps.length()}",
    )
  }
  for sample in 0..<3 {
    for turn in 0..<2 {
      let use_map = (sample + turn) % 2 == 0
      let selected = if use_map { baseline } else { heaps }
      let start = @bench.monotonic_clock_start()
      let cpu = @sys.spmd_cpu_time_microseconds()
      let result = self.run(selected, payload, metric)
      let elapsed = @bench.monotonic_clock_end(start)
      let used = match (cpu, @sys.spmd_cpu_time_microseconds()) {
        (Some(a), Some(b)) => (b - a).to_string()
        _ => "unavailable"
      }
      assert_eq(result, expected)
      println(
        "MLD \{self.name} sample \{sample} Map=\{use_map} wall/cpu us \{elapsed}/\{used}",
      )
    }
  }
}

///|
test "MLD worker heap sets retain only the touched pages across graph changes" {
  let before = @sys.peak_resident_memory_bytes()
  let engines = Array::makei(12, _ => MLDSearchEngineData::new())
  for round in 0..<8 {
    let boundary = 0x7fffffff - round
    for engine in engines {
      engine.initialize_or_clear_first_thread_local_storage(
        0x7fffffff, boundary,
      )
      engine.initialize_or_clear_many_to_many_thread_local_storage(
        0x7fffffff, boundary,
      )
      engine.initialize_or_clear_map_matching_thread_local_storage(
        0x7fffffff, boundary,
      )
      let forward = engine.forward_heap_1.unwrap()
      let reverse = engine.reverse_heap_1.unwrap()
      let table = engine.many_to_many_heap.unwrap()
      let left = engine.map_matching_forward_heap_1.unwrap()
      let right = engine.map_matching_reverse_heap_1.unwrap()
      for i in 0..<256 {
        let node = if i < 128 {
          ((round * 128 + i) * 64).reinterpret_as_uint()
        } else {
          0x80000000U + i.reinterpret_as_uint()
        }
        let weight : @base.EdgeWeight = @base.to_alias(i)
        let route = MultiLayerDijkstraHeapData::new_from_parent(node)
        let matching = MapMatchingMultiLayerDijkstraHeapData::new_from_parent(
          node,
        )
        forward.insert(node, weight, route)
        reverse.insert(node, weight, route)
        left.insert(node, weight, matching)
        right.insert(node, weight, matching)
        table.insert(
          node,
          weight,
          ManyToManyMultiLayerDijkstraHeapData::new_from_parent(
            node,
            @base.to_alias(i),
            @base.to_alias(1.0F),
          ),
        )
      }
    }
  }
  let after = @sys.peak_resident_memory_bytes()
  for engine in engines {
    let last = 0x800000ffU
    assert_eq(engine.forward_heap_1.unwrap().index_if_was_inserted(last), 255)
    assert_eq(engine.reverse_heap_1.unwrap().index_if_was_inserted(last), 255)
    assert_eq(
      engine.many_to_many_heap.unwrap().index_if_was_inserted(last),
      255,
    )
    assert_eq(
      engine.map_matching_forward_heap_1.unwrap().index_if_was_inserted(last),
      255,
    )
    assert_eq(
      engine.map_matching_reverse_heap_1.unwrap().index_if_was_inserted(last),
      255,
    )
  }
  if before is Some(start) && after is Some(end) {
    println(
      "MLD 12 sets of five heaps, process peak RSS bytes before/after \{start}/\{end}",
    )
  }
}

///|
test "MLD route, table, matching and scattered heap traces" {
  let engine = MLDSearchEngineData::new()
  let nodes = 0x7fffffff
  let route : MLDTrace = {
    name: "route",
    boundary: 8192,
    count: 512,
    rounds: 96,
    sparse_every: 5,
  }
  engine.initialize_or_clear_first_thread_local_storage(nodes, route.boundary)
  route.compare(
    [engine.forward_heap_1.unwrap(), engine.reverse_heap_1.unwrap()],
    node => MultiLayerDijkstraHeapData::new(node, node < 8192),
    data => data.parent,
  )
  let table : MLDTrace = {
    name: "table",
    boundary: 4096,
    count: 4096,
    rounds: 50,
    sparse_every: 8,
  }
  engine.initialize_or_clear_many_to_many_thread_local_storage(
    nodes,
    table.boundary,
  )
  table.compare(
    [engine.many_to_many_heap.unwrap()],
    node => {
      ManyToManyMultiLayerDijkstraHeapData::new_from_parent(
        node,
        @base.to_alias((node & 255U).reinterpret_as_int()),
        @base.to_alias(1.0F),
      )
    },
    data => data.parent + data.duration.value().reinterpret_as_uint(),
  )
  let matching : MLDTrace = {
    name: "match",
    boundary: 65536,
    count: 128,
    rounds: 320,
    sparse_every: 2,
  }
  engine.initialize_or_clear_map_matching_thread_local_storage(
    nodes,
    matching.boundary,
  )
  matching.compare(
    [
      engine.map_matching_forward_heap_1.unwrap(),
      engine.map_matching_reverse_heap_1.unwrap(),
    ],
    node => {
      MapMatchingMultiLayerDijkstraHeapData::new(
        node,
        false,
        @base.to_alias(5.0F),
      )
    },
    data => data.parent + data.distance.value().reinterpret_as_uint(),
  )
  let scattered : MLDTrace = {
    name: "scattered",
    boundary: nodes,
    count: 256,
    rounds: 160,
    sparse_every: 1,
  }
  let large = MLDSearchEngineData::new()
  large.initialize_or_clear_first_thread_local_storage(
    nodes,
    scattered.boundary,
  )
  scattered.compare(
    [large.forward_heap_1.unwrap(), large.reverse_heap_1.unwrap()],
    MultiLayerDijkstraHeapData::new_from_parent,
    data => data.parent,
  )
}
