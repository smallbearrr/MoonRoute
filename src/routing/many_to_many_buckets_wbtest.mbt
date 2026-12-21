// MoonRoute infrastructure, no OSRM source.

///|
priv struct SortedBuckets[P] {
  probe : P
}

///|
impl[P : TableProbe] MLDBucketLayout for SortedBuckets[P] with fn prepare(
  self,
  buckets,
) {
  sort_table_buckets(buckets, false, self.probe)
}

///|
#inline
impl[P : TableProbe] MLDBucketLayout for SortedBuckets[P] with fn lookup(
  self,
  buckets,
  node,
  _,
) {
  {
    first: first_table_bucket(buckets, node, self.probe),
    last: buckets.length(),
  }
}

///|
#inline
impl[P : TableProbe] MLDBucketLayout for SortedBuckets[P] with fn matches(
  _,
  actual,
  node,
) {
  actual == node
}

///|
// Keep the endpoint-index comparisons on their original bucket layout.
fn[
  Facade : @engine_datafacade.BaseDataFacade + @engine_datafacade.MLDAlgorithmDataFacade,
  P : TableProbe,
] search_mld_table(
  engine : @engine_types.MLDSearchEngineData,
  facade : Facade,
  candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  sources : ArrayView[Int32],
  targets : ArrayView[Int32],
  distance : Bool,
  probe : P,
  use_index~ : Bool,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) {
  search_mld_table_with_layout(
    engine,
    facade,
    candidates,
    sources,
    targets,
    distance,
    probe,
    SortedBuckets::{ probe, },
    use_index~,
  )
}

///|
priv struct BucketTrace[B] {
  layout : B
  rows : Array[Array[@base.NodeID]]
  backward : Array[(Int32, @base.NodeID)]
  mut unique : Int32
  mut misses : Int32
  mut matched : Int32
}

///|
fn[B] BucketTrace::new(layout : B, rows : Int32) -> BucketTrace[B] {
  {
    layout,
    rows: Array::makei(rows, _ => []),
    backward: [],
    unique: 0,
    misses: 0,
    matched: 0,
  }
}

///|
impl[B : MLDBucketLayout] MLDBucketLayout for BucketTrace[B] with fn prepare(
  self,
  buckets,
) {
  let nodes : Map[@base.NodeID, Unit] = Map([])
  for bucket in buckets {
    self.backward.push((bucket.column, bucket.node))
    nodes[bucket.node] = ()
  }
  self.unique = nodes.length()
  self.layout.prepare(buckets)
}

///|
impl[B : MLDBucketLayout] MLDBucketLayout for BucketTrace[B] with fn lookup(
  self,
  buckets,
  node,
  row,
) {
  self.rows[row].push(node)
  let span = self.layout.lookup(buckets, node, row)
  if span.first == span.last || buckets[span.first].node != node {
    self.misses += 1
  }
  span
}

///|
impl[B : MLDBucketLayout] MLDBucketLayout for BucketTrace[B] with fn matches(
  self,
  actual,
  node,
) {
  let matches = self.layout.matches(actual, node)
  if matches && actual == node {
    self.matched += 1
  }
  matches
}

///|
fn check_bucket_layouts(
  facade : @engine_datafacade.ContiguousInternalMemoryDataFacade[
    @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
  ],
  candidates : Array[@engine_types.PhantomNodeCandidates],
  sources : Array[Int32],
  targets : Array[Int32],
  distance : Bool,
) -> (Array[@base.EdgeDuration], Array[@base.EdgeDistance]) raise {
  let height = sources.length()
  let width = targets.length()
  let rows = height.min(width)
  let engine = @engine_types.MLDSearchEngineData::new()
  let levels = facade.algorithm
    .get_multi_level_partition()
    .get_number_of_levels()
    .to_int()
  let baseline = TableStats::new(levels)
  let indexed = TableStats::new(levels)
  let old = BucketTrace::new(SortedBuckets::{ probe: baseline, }, rows)
  let current = BucketTrace::new(MLDBucketIndex::{ slots: [], }, rows)
  let expected = search_mld_table_with_layout(
    engine,
    facade,
    candidates,
    sources,
    targets,
    distance,
    baseline,
    old,
    use_index=true,
  )
  let bits = expected.1.map(d => d.value().reinterpret_as_uint())
  fn check(
    result : (Array[@base.EdgeDuration], Array[@base.EdgeDistance]),
  ) -> Unit raise {
    assert_eq(result.0.length(), height * width)
    assert_eq(result.1.length(), if distance { height * width } else { 0 })
    assert_true(result.0 == expected.0)
    assert_true(result.1.map(d => d.value().reinterpret_as_uint()) == bits)
  }
  check(
    search_mld_table_with_layout(
      engine,
      facade,
      candidates,
      sources,
      targets,
      distance,
      indexed,
      current,
      use_index=true,
    ),
  )
  check(
    many_to_many_search_mld(
      engine, facade, candidates, sources, targets, distance,
    ),
  )
  // Compare the full sequence of settled nodes in each direction. The old
  // scan also visited the next node to detect the end of an equal range.
  assert_true(current.backward == old.backward)
  assert_true(current.rows == old.rows)
  assert_eq(current.misses, old.misses)
  assert_eq(current.matched, old.matched)
  let work = baseline.work
  assert_true(
    indexed.work == { ..work, sort: 0, binary: 0, scan: old.matched, },
  )
  let slots = current.layout.slots.length()
  let lookups = current.rows.fold(init=0, (sum, row) => sum + row.length())
  if rows == 1 {
    assert_eq(slots + work.buckets + lookups, 0)
  } else if rows > 1 {
    assert_true(slots <= (current.unique * 3).max(16))
    assert_eq(
      work.settled.fold(init=0, (sum, n) => sum + n),
      lookups + work.buckets,
    )
    assert_true(work.scan >= old.matched && work.scan <= old.matched + lookups)
  }
  if distance && rows > 0 {
    // Interleave warmed, uninstrumented entry points. Keep comparison and
    // bit conversion outside both timers.
    let sorted_us = []
    let indexed_us = []
    for round in 0..<5 {
      for direct in [round % 2 == 0, round % 2 != 0] {
        let start = @bench.monotonic_clock_start()
        let result = if direct {
          many_to_many_search_mld(
            engine, facade, candidates, sources, targets, distance,
          )
        } else {
          search_mld_table(
            engine,
            facade,
            candidates,
            sources,
            targets,
            distance,
            (),
            use_index=true,
          )
        }
        let elapsed = @bench.monotonic_clock_end(start)
        if direct {
          indexed_us.push(elapsed)
        } else {
          sorted_us.push(elapsed)
        }
        check(result)
      }
    }
    sorted_us.sort()
    indexed_us.sort()
    let per_row = current.rows.map(row => row.length())
    per_row.sort()
    // Payload bound including simultaneous old/new buffers during growth.
    // Bucket capacity grows by at least floor(3/2 * old), slots double
    // after all appends. Count the batch throughout as a conservative bound.
    let capacity = work.bucket_capacity
    let previous = (2 * capacity + 1) / 3
    let batch_bytes = if rows > 1 { TABLE_BUCKET_BATCH_SIZE * 24 } else { 0 }
    let append_peak = batch_bytes + 24 * (capacity + previous)
    let slot_peak = 12 * (if slots > 16 { slots + slots / 2 } else { slots })
    let peak = append_peak.max(batch_bytes + 24 * capacity + slot_peak)
    println(
      "MLD buckets \{height}x\{width} rows=\{per_row[0]}..\{per_row[rows - 1]} lookups=\{lookups} misses=\{current.misses} buckets=\{work.buckets} unique=\{current.unique} sort=\{work.sort} binary=\{work.binary} scans=\{work.scan}/\{current.matched} slots=\{slots} peak_bytes_bound=\{append_peak}/\{peak} sorted_us=\{sorted_us[2]} indexed_us=\{indexed_us[2]}",
    )
  }
  expected
}

///|
test "MLD bucket ranges preserve both search traces and matrix bits" {
  let facade = mld_table_test_facade(ring_size=1000)
  let candidates = Array::makei(100, i => {
    [ring_phantom((i * 10).reinterpret_as_uint(), reverse=i % 2 == 1)]
  })
  for
    (height, width) in [
      (0, 2),
      (2, 0),
      (1, 1),
      (1, 100),
      (100, 1),
      (8, 16),
      (16, 8),
      (24, 24),
      (100, 100),
    ] {
    let sources = Array::makei(height, i => i * 37 % 100)
    let targets = Array::makei(width, i => (i * 53 + 17) % 100)
    for distance in [false, true] {
      ignore(
        check_bucket_layouts(facade, candidates, sources, targets, distance),
      )
    }
  }
}

///|
test "MLD sparse nodes keep duplicate column seeds and reject a negative road leg" {
  let facade = mld_table_test_facade(isolated_nodes=65530)
  let node = 65535U
  fn target(duration : Int32, distance : Float) -> @engine_types.PhantomNode {
    let phantom = ring_phantom(node)
    phantom.forward_weight = @base.to_alias(3)
    phantom.forward_duration = @base.to_alias(duration)
    phantom.forward_distance = @base.to_alias(distance)
    phantom
  }
  let past = ring_phantom(node)
  past.forward_weight = @base.to_alias(5)
  past.approach_weight = @base.to_alias(8)
  let candidates = [
    [ring_phantom(node)],
    [past],
    [target(5, 0.5F), target(4, 2.5F), target(4, 1.25F)],
    [ring_phantom(0)],
    [ring_phantom(5)],
    [ring_phantom(32768U)],
    [],
  ]
  let sources = [0, 1, 3, 5]
  let targets = [2, 4, 2, 5, 6]
  for distance in [false, true] {
    for start in [sources, sources + sources] {
      let (durations, lengths) = check_bucket_layouts(
        facade, candidates, start, targets, distance,
      )
      assert_eq(durations[0].value(), 4)
      assert_eq(durations[2].value(), 4)
      assert_true(durations[1] == @base.maximal_edge_duration)
      assert_true(durations[4] == @base.maximal_edge_duration)
      assert_true(durations[5] == @base.maximal_edge_duration)
      assert_eq(durations[18].value(), 0)
      if distance {
        assert_eq(lengths[0].value(), 1.25F)
        assert_true(lengths[5] == @base.invalid_edge_distance)
      }
    }
    ignore(check_bucket_layouts(facade, candidates, [0, 1], [6, 6], distance))
  }
  // A column spans multiple batches. Repeated columns must preserve all
  // records through slot growth, including the final partial batch.
  let spread = Array::makei(300, i => {
    ring_phantom((128 + i * 193).reinterpret_as_uint())
  })
  let (durations, _) = check_bucket_layouts(
    facade,
    [[spread[0]], [spread[299]], spread],
    [0, 1],
    [2, 2, 2],
    true,
  )
  assert_eq(durations.map(d => d.value()), [0, 0, 0, 0, 0, 0])
}
