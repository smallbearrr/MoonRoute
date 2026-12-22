// MoonRoute infrastructure, no OSRM source.

// Native grid measurements (GCC -O2, graph construction excluded). Three
// runs per implementation of the single-worker entry point, with one
// warm-up and five samples per run. Times are medians in microseconds.
//                     CPU                     wall
// QueryHeap           70594 70518 71007       70715 70676 71140
// CellQueue           37428 38593 36654       37514 38679 36726
//
// The paired grid test uses the same level search with both queue types.
// Its diagnostic pass times individual operations including timer overhead.
// Median ns/call across three passes, in QueryHeap / CellQueue order:
// clear 27/22, insert 67/36, improve 64/44, lookup 32/25, pop 199/74,
// empty 20/22, node_at 23/23, weight_at 25/21, data_at 34/21.
//
// The generated native C (debug checks enabled) contains five direct
// moonbit_malloc sites in QueryHeap.sift_down and one in sift_up. The
// specialized delete_min_index, minimum_key_index and sift_up contain zero.
// QueryHeap lookup, insert and clear each call one index closure via ->code.
// The corresponding CellQueue functions have no indirect calls. These counts
// cover the function bodies only, excluding buffer growth and callees.
//
// Peak RSS increments in bytes per queue (three fresh processes per type,
// 96 retained queues per process, 65536 nodes, 3001 inserts at stride 21):
// QueryHeap 540544 540544 540544    CellQueue 539178 539178 539178
// The grid test also prints actual buffer capacities after all searches.
//
// Initial selection experiment, default native test compiler, median CPU us
// over three rounds of five samples each, alternating the four queues.
// The old heap used the same static adapter as the other three here.
//                         QueryHeap    scan    four-way    hybrid
// Seeded ring (peak 19)       39612   24876       25667     24968
// Grid (peak 70)             184922   94071      105527     96701
// Sparse tree (peak 2940)      3297    4822        1601      1803
// The tree has 60 branches with 49 leaves each, spaced ten node IDs apart.
// The scan wins on small frontiers but loses on the tree. Promotion bounds
// its worst-case work even for sizes beyond the measured range.

///|
/// A separate instrumented pass checks the exact operation stream. Each
/// duration includes the same clock and callback overhead on both sides.
priv struct QueueCost {
  time_calls : Bool
  mut calls : Int32
  mut reference_us : Double
  mut candidate_us : Double
}

///|
fn QueueCost::new() -> QueueCost {
  // Host clock calls can dominate the portable backend. Keep the full
  // lockstep check there and time the whole search at the outer boundary.
  {
    time_calls: @sys.spmd_cpu_time_microseconds() is Some(_),
    calls: 0,
    reference_us: 0.0,
    candidate_us: 0.0,
  }
}

///|
fn[T] QueueCost::measure(
  self : QueueCost,
  reference : () -> T,
  candidate : () -> T,
) -> (T, T) {
  self.calls += 1
  if !self.time_calls {
    return (reference(), candidate())
  }
  let start = @bench.monotonic_clock_start()
  let a = reference()
  self.reference_us += @bench.monotonic_clock_end(start)
  let start = @bench.monotonic_clock_start()
  let b = candidate()
  self.candidate_us += @bench.monotonic_clock_end(start)
  (a, b)
}

///|
fn QueueCost::report(self : QueueCost, operation : String) -> Unit {
  if !self.time_calls {
    return
  }
  let scale = 1000.0 / self.calls.to_double()
  println(
    "QUEUE \{operation} calls=\{self.calls} ns/op QueryHeap=\{(scale*self.reference_us).to_int()} CellQueue=\{(scale*self.candidate_us).to_int()}",
  )
}

///|
priv struct GridQueueProbe {
  reference : CellHeap[Int32]
  candidate : CellQueue
  resets : QueueCost
  inserts : QueueCost
  updates : QueueCost
  lookups : QueueCost
  pops : QueueCost
  empty_checks : QueueCost
  node_reads : QueueCost
  weight_reads : QueueCost
  data_reads : QueueCost
  mut level : Int32
  histogram : Array[Array[Int32]]
  mut order : UInt64
  mut searches : Int32
  mut mismatches : Int32
}

///|
impl SearchQueue for GridQueueProbe with fn clear(self) {
  ignore(
    self.resets.measure(() => self.reference.clear(), () => {
      SearchQueue::clear(self.candidate)
    }),
  )
}

///|
impl SearchQueue for GridQueueProbe with fn insert(self, node, weight, data) {
  if self.reference.occupancy() == 0 {
    self.searches += 1
  }
  ignore(
    self.inserts.measure(() => self.reference.insert(node, weight, data), () => {
      SearchQueue::insert(self.candidate, node, weight, data)
    }),
  )
}

///|
impl SearchQueue for GridQueueProbe with fn improve(self, slot, weight, data) {
  ignore(
    self.updates.measure(
      () => {
        self.reference.decrease_key_at(slot, weight)
        self.reference.set_data_at(slot, data)
      },
      () => SearchQueue::improve(self.candidate, slot, weight, data),
    ),
  )
}

///|
impl SearchQueue for GridQueueProbe with fn index_if_was_inserted(self, node) {
  let (a, b) = self.lookups.measure(
    () => self.reference.index_if_was_inserted(node),
    () => SearchQueue::index_if_was_inserted(self.candidate, node),
  )
  if a != b {
    self.mismatches += 1
  }
  a
}

///|
impl SearchQueue for GridQueueProbe with fn delete_min_index(self) {
  let size = self.reference.size()
  if size != self.candidate.size {
    self.mismatches += 1
  }
  let bucket = if size < 8 {
    0
  } else if size < 32 {
    1
  } else if size < 128 {
    2
  } else {
    3
  }
  self.histogram[self.level - 1][bucket] += 1
  let (a, b) = self.pops.measure(() => self.reference.delete_min_index(), () => {
    SearchQueue::delete_min_index(self.candidate)
  })
  let node = self.reference.node_at(a)
  if a != b ||
    node != SearchQueue::node_at(self.candidate, b) ||
    self.reference.weight_at(a) != SearchQueue::weight_at(self.candidate, b) {
    self.mismatches += 1
  }
  self.order = (self.order ^ ((node.to_uint64() << 32) | a.to_uint64())) *
    1099511628211UL
  a
}

///|
impl SearchQueue for GridQueueProbe with fn empty(self) {
  let (a, b) = self.empty_checks.measure(() => self.reference.empty(), () => {
    SearchQueue::empty(self.candidate)
  })
  if a != b {
    self.mismatches += 1
  }
  a
}

///|
impl SearchQueue for GridQueueProbe with fn node_at(self, slot) {
  let (a, b) = self.node_reads.measure(() => self.reference.node_at(slot), () => {
    SearchQueue::node_at(self.candidate, slot)
  })
  if a != b {
    self.mismatches += 1
  }
  a
}

///|
impl SearchQueue for GridQueueProbe with fn weight_at(self, slot) {
  let (a, b) = self.weight_reads.measure(() => self.reference.weight_at(slot), () => {
    SearchQueue::weight_at(self.candidate, slot)
  })
  if a != b {
    self.mismatches += 1
  }
  a
}

///|
impl SearchQueue for GridQueueProbe with fn data_at(self, slot) {
  let (a, b) = self.data_reads.measure(() => self.reference.data_at(slot), () => {
    SearchQueue::data_at(self.candidate, slot)
  })
  if a.duration != b.duration ||
    a.from_clique != b.from_clique ||
    a.distance.reinterpret_as_uint() != b.distance.reinterpret_as_uint() {
    self.mismatches += 1
  }
  a
}

///|
fn profile_grid_search(
  customizer : CellCustomizer,
  adapter : PartitionGraphAdapter,
  storage : @mld_data.CellStorage,
  filters : Array[Array[Bool]],
) -> Unit raise {
  let n = adapter.graph.get_number_of_nodes()
  let probe : GridQueueProbe = {
    reference: @ds.QueryHeap::new(n),
    candidate: CellQueue::new(n),
    resets: QueueCost::new(),
    inserts: QueueCost::new(),
    updates: QueueCost::new(),
    lookups: QueueCost::new(),
    pops: QueueCost::new(),
    empty_checks: QueueCost::new(),
    node_reads: QueueCost::new(),
    weight_reads: QueueCost::new(),
    data_reads: QueueCost::new(),
    level: 1,
    searches: 0,
    mismatches: 0,
    histogram: Array::makei(3, _ => Array::make(4, 0)),
    order: 14695981039346656037UL,
  }
  let stamps = DestinationStamps::new(n)
  for filter in filters {
    let metric = storage.make_metric()
    for level in 1..<=3 {
      probe.level = level
      let id = level.to_byte()
      customizer.customize_level(
        adapter,
        probe,
        stamps,
        storage,
        filter[:],
        metric,
        id,
        customizer.partition.get_number_of_cells(id).reinterpret_as_int(),
        customizer.make_subcell_index(adapter, id)[:],
      )
    }
  }
  assert_eq(probe.mismatches, 0)
  assert_eq(probe.searches, 1600)
  assert_eq(probe.order, 15654764008374804969UL)
  assert_eq(probe.pops.calls, 189094)
  assert_eq(probe.histogram, [
    [10957, 132829, 0, 0],
    [3702, 16184, 10239, 0],
    [982, 7338, 6863, 0],
  ])
  probe.resets.report("clear")
  probe.inserts.report("insert")
  probe.updates.report("improve")
  probe.lookups.report("lookup")
  probe.pops.report("pop")
  probe.empty_checks.report("empty")
  probe.node_reads.report("node_at")
  probe.weight_reads.report("weight_at")
  probe.data_reads.report("data_at")
  let old = probe.reference
  let new_queue = probe.candidate
  println(
    "QUEUE capacity QueryHeap nodes=\{old.nodes.capacity()} weights=\{old.weights.capacity()} data=\{old.data.capacity()} handles=\{old.handles.capacity()} keys=\{old.heap.capacity()} CellQueue labels=\{new_queue.labels.length()} handles=\{new_queue.handles.length()} keys=\{new_queue.keys.length()}",
  )
}
