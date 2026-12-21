// MoonRoute infrastructure, no OSRM source.

///|
// These counts must be independent of the query-level lookup strategy.
#derive(Eq)
priv struct TableTraversal {
  settled : Array[Int32]
  border : Array[Int32]
  clique : Array[Int32]
  boundary : Array[Int32]
  mut direct : Int32
  mut buckets : Int32
  mut bucket_capacity : Int32
  mut sort : Int32
  mut binary : Int32
  mut scan : Int32
  mut peak_occupied : Int32
  mut peak_live : Int32
}

///|
priv struct TableStats {
  work : TableTraversal
  mut linear : Int32
  mut sort : Int32
  mut binary : Int32
  mut neighbors : Int32
  mut index_capacity : Int32
  mut heap_start_time : @bench.Timestamp
  mut heap_us : Double
}

///|
fn TableStats::new(levels : Int32) -> TableStats {
  {
    work: {
      settled: Array::make(levels, 0),
      border: Array::make(levels, 0),
      clique: Array::make(levels, 0),
      boundary: Array::make(levels, 0),
      direct: 0,
      buckets: 0,
      bucket_capacity: 0,
      sort: 0,
      binary: 0,
      scan: 0,
      peak_occupied: 0,
      peak_live: 0,
    },
    linear: 0,
    sort: 0,
    binary: 0,
    neighbors: 0,
    index_capacity: 0,
    heap_start_time: @bench.monotonic_clock_start(),
    heap_us: 0.0,
  }
}

///|
impl TableProbe for TableStats with fn count(self, event) {
  match event {
    LinearEndpoint => self.linear += 1
    EndpointSort => self.sort += 1
    EndpointBinary => self.binary += 1
    EndpointNeighbor => self.neighbors += 1
    DirectSeed => self.work.direct += 1
    BucketSort => self.work.sort += 1
    BucketBinary => self.work.binary += 1
    BucketScan => self.work.scan += 1
  }
}

///|
impl TableProbe for TableStats with fn visit(self, event, level) {
  let counts = match event {
    Settled => self.work.settled
    Clique => self.work.clique
    Border => self.work.border
  }
  counts[level.to_int()] += 1
}

///|
impl TableProbe for TableStats with fn boundary(
  self,
  cell,
  node,
  forward,
  level,
) {
  // Each getter scans through the first match, or the whole boundary
  // on a miss. Measure that prefix on the queried cell for all three.
  let boundary = if forward {
    cell.get_source_nodes()
  } else {
    cell.get_destination_nodes()
  }
  for id in boundary {
    self.work.boundary[level.to_int()] += 3
    if id == node {
      break
    }
  }
}

///|
impl TableProbe for TableStats with fn endpoints(self, endpoints) {
  self.index_capacity = endpoints.capacity()
}

///|
impl TableProbe for TableStats with fn buckets(self, buckets) {
  self.work.buckets = buckets.length()
  self.work.bucket_capacity = buckets.capacity()
}

///|
impl TableProbe for TableStats with fn heap_start(self, heap) {
  self.work.peak_live = self.work.peak_live.max(heap.size())
  self.heap_start_time = @bench.monotonic_clock_start()
}

///|
impl TableProbe for TableStats with fn heap_end(self, heap) {
  // Only delete-min and update (including unsuccessful update attempts).
  self.heap_us += @bench.monotonic_clock_end(self.heap_start_time)
  self.work.peak_occupied = self.work.peak_occupied.max(heap.occupancy())
  self.work.peak_live = self.work.peak_live.max(heap.size())
}

///|
fn compare_mld_table(
  label : String,
  facade : @engine_datafacade.ContiguousInternalMemoryDataFacade[
    @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
  ],
  candidates : Array[@engine_types.PhantomNodeCandidates],
  sources : Array[Int32],
  targets : Array[Int32],
) -> Unit raise {
  let shape = "\{label} \{sources.length()}x\{targets.length()}"
  let engine = @engine_types.MLDSearchEngineData::new()
  let (times, lengths) = many_to_many_search_mld(
    engine, facade, candidates, sources, targets, true,
  )
  let bits = lengths.map(d => d.value().reinterpret_as_uint())
  fn check(
    result : (Array[@base.EdgeDuration], Array[@base.EdgeDistance]),
  ) -> Unit raise {
    assert_true(result.0 == times && result.1 == lengths)
    assert_true(result.1.map(d => d.value().reinterpret_as_uint()) == bits)
  }
  let levels = facade.algorithm
    .get_multi_level_partition()
    .get_number_of_levels()
    .to_int()
  let baseline = TableStats::new(levels)
  let indexed = TableStats::new(levels)
  for (probe, use_index) in [(baseline, false), (indexed, true)] {
    check(
      search_mld_table(
        engine,
        facade,
        candidates,
        sources,
        targets,
        true,
        probe,
        use_index~,
      ),
    )
  }
  let work = baseline.work
  assert_true(indexed.work == work)
  assert_eq(baseline.sort + baseline.binary + baseline.neighbors, 0)
  let settled = work.settled.fold(init=0, (total, n) => total + n)
  assert_true(settled > 0 && work.border[0] > 0)
  if sources.length() == 1 || targets.length() == 1 {
    // Each selected list on these fixtures has one enabled segment.
    assert_eq(baseline.linear, settled * (sources.length() + targets.length()))
    assert_eq(indexed.linear, 0)
    assert_true(indexed.sort > 0 && indexed.binary > 0)
    assert_true(
      indexed.neighbors >= settled && indexed.neighbors <= 2 * settled,
    )
    assert_true(indexed.neighbors + indexed.binary < baseline.linear)
    // A very short search can spend more comparisons building the index
    // than it saves on lookups. Include sorting in the long-search check.
    if settled >= 100 {
      assert_true(
        indexed.neighbors + indexed.sort + indexed.binary < baseline.linear,
      )
    }
    // The one-way endpoint map has no sorted buckets.
    assert_eq(work.buckets + work.sort + work.binary + work.scan, 0)
  } else {
    assert_eq(baseline.linear, settled)
    assert_eq(indexed.linear, baseline.linear)
    assert_eq(indexed.sort + indexed.binary + indexed.neighbors, 0)
    assert_true(
      work.buckets > 0 && work.sort > 0 && work.binary > 0 && work.scan > 0,
    )
    assert_true(work.clique[1] > 0 && work.boundary[1] >= 3 * work.clique[1])
  }
  // Alternate the order on a warmed heap. Timed calls use the ordinary
  // no-op specialization, with all output checks outside the timer.
  let scan_us = []
  let index_us = []
  for round in 0..<3 {
    for use_index in [round == 1, round != 1] {
      let start = @bench.monotonic_clock_start()
      let result = search_mld_table(
        engine,
        facade,
        candidates,
        sources,
        targets,
        true,
        (),
        use_index~,
      )
      let elapsed = @bench.monotonic_clock_end(start)
      if use_index {
        index_us.push(elapsed)
      } else {
        scan_us.push(elapsed)
      }
      check(result)
    }
  }
  let heap = engine.many_to_many_heap.unwrap()
  println(
    "MLD \{shape} linear_us=\{@debug.to_string(scan_us)} candidate_us=\{@debug.to_string(index_us)} linear=\{baseline.linear} candidate_linear=\{indexed.linear} sort=\{indexed.sort} binary=\{indexed.binary} neighbors=\{indexed.neighbors} index_bytes=\{4 * indexed.index_capacity}",
  )
  println(
    "MLD \{shape} direct=\{work.direct} settled=\{@debug.to_string(work.settled)} border=\{@debug.to_string(work.border)} clique=\{@debug.to_string(work.clique)} boundary=\{@debug.to_string(work.boundary)} buckets=\{work.buckets} bucket_sort=\{work.sort} bucket_binary=\{work.binary} bucket_scan=\{work.scan} bucket_bytes=\{24 * work.bucket_capacity}",
  )
  println(
    "MLD \{shape} heap_update_pop_us=\{baseline.heap_us},\{indexed.heap_us} peak_occupied=\{work.peak_occupied} peak_live=\{work.peak_live} capacity=\{heap.nodes.capacity()}",
  )
}
