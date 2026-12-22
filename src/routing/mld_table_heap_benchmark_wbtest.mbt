// MoonRoute infrastructure, no OSRM source.

///|
// Control with the same packed keys, direct index and equal-key handling,
// fetching the record on every hit to isolate the cost of rejected updates.
fn eager_table_update(
  heap : MLDTableHeap,
  node : UInt32,
  weight : Int32,
  parent : UInt32,
  clique : Bool,
  duration : Int32,
  distance : Float,
  approach : @base.EdgeWeight,
) -> Unit {
  let slot = heap.index.peek_index(node)
  let slots = heap.slots
  if slot >= 0 {
    let previous = slots.weight_at(slot).value()
    let current = slots.data_at(slot)
    if weight > previous || slots.was_removed_at(slot) {
      return
    }
    if weight == previous {
      guard duration < current.duration.value() ||
        (
          duration == current.duration.value() &&
          (
            distance.compare(current.distance.value()) < 0 ||
            (distance == current.distance.value() && parent < current.parent)
          )
        ) else {
        return
      }
    } else {
      slots.weights[slot] = @base.to_alias(weight)
      heap.sift_up(slots.handles[slot], table_heap_key(weight, slot))
    }
  }
  let data = @engine_types.ManyToManyMultiLayerDijkstraHeapData::new(
    parent,
    clique,
    @base.to_alias(duration),
    @base.to_alias(distance),
    approach,
  )
  if slot < 0 {
    heap.insert(node, @base.to_alias(weight), data)
  } else {
    slots.set_data_at(slot, data)
  }
}

///|
#inline
fn table_heap_trace(
  slots : @engine_types.ManyToManyMLDQueryHeap,
  clear : () -> Unit,
  pop : () -> Int32,
  update : (UInt32, Int32, UInt32, Int32) -> Unit,
) -> UInt64 {
  let mut checksum = 0UL
  for width in [32, 64, 128, 256, 512] {
    for round in 0..<10 {
      clear()
      // One new slot per step, then seven revisits including equal keys,
      // decreases, and worse proposals to both live and settled nodes.
      for i in 0..<1658 {
        if i >= width {
          let slot = pop()
          checksum = checksum * 31UL +
            slot.to_uint64() +
            slots.data_at(slot).duration.value().to_uint64()
        }
        for step in 0..<8 {
          let id = match step {
            0 | 1 | 2 => i
            3 => i / 2
            _ => (i - step * 17 % width).max(0)
          }
          let node = if id % 8 == 0 {
            0x80000000U + (id * 65537 + round).reinterpret_as_uint()
          } else {
            ((id * 37 + round * 64) % 8192).reinterpret_as_uint()
          }
          let base = id + id * 37 % width
          let weight = match step {
            0 => base
            1 if i % 5 == 0 => base
            2 if i % 7 == 0 => base - 13
            _ => base + step
          }
          update(node, weight, i.reinterpret_as_uint(), i + 7 - step)
        }
      }
      for _ in 0..<width {
        let slot = pop()
        checksum = checksum * 31UL +
          slot.to_uint64() +
          slots.data_at(slot).duration.value().to_uint64()
      }
    }
  }
  checksum
}

///|
test "MLD packed trace with 32 to 512 live keys and 1658 retained slots" {
  let baseline = @engine_types.MLDSearchEngineData::new()
  let engine = @engine_types.MLDSearchEngineData::new()
  let nodes = 0x7fffffff
  let boundary = 8192
  baseline.initialize_or_clear_many_to_many_thread_local_storage(
    nodes, boundary,
  )
  let old = baseline.many_to_many_heap.unwrap()
  fn generic() -> UInt64 {
    table_heap_trace(old, () => old.clear(), () => old.delete_min_index(), (
      node,
      weight,
      parent,
      duration,
    ) => {
      reference_table_update(
        old,
        node,
        weight,
        parent,
        false,
        duration,
        Float::from_int(duration),
        @base.to_alias(0),
      )
    })
  }
  fn packed(eager : Bool) -> UInt64 {
    let heap = MLDTableHeap::new(engine, nodes, boundary)
    defer heap.finish()
    if eager {
      table_heap_trace(
        heap.slots,
        () => heap.clear(),
        () => heap.delete_min_index(),
        (node, weight, parent, duration) => {
          eager_table_update(
            heap,
            node,
            weight,
            parent,
            false,
            duration,
            Float::from_int(duration),
            @base.to_alias(0),
          )
        },
      )
    } else {
      table_heap_trace(
        heap.slots,
        () => heap.clear(),
        () => heap.delete_min_index(),
        (node, weight, parent, duration) => {
          update_mld_table_heap(
            heap,
            node,
            weight,
            parent,
            false,
            duration,
            Float::from_int(duration),
            @base.to_alias(0),
          )
        },
      )
    }
  }
  let before = @sys.peak_resident_memory_bytes()
  let expected = generic()
  let after_old = @sys.peak_resident_memory_bytes()
  assert_eq(packed(true), expected)
  assert_eq(packed(false), expected)
  let current = engine.many_to_many_heap.unwrap()
  assert_eq(current.occupancy(), 1658)
  assert_eq(current.handles, old.handles)
  assert_eq(current.nodes, old.nodes)
  assert_true(current.weights == old.weights)
  for i, node in old.nodes {
    assert_eq(current.index_if_was_inserted(node), i)
    assert_eq(
      current.data_at(i).duration.value(),
      old.data_at(i).duration.value(),
    )
  }
  let samples : Array[Array[Double]] = [[], [], []]
  for round in 0..<3 {
    for turn in 0..<3 {
      let variant = (round + turn) % 3
      let start = @bench.monotonic_clock_start()
      let actual = if variant == 0 { generic() } else { packed(variant == 1) }
      let elapsed = @bench.monotonic_clock_end(start)
      assert_eq(actual, expected)
      samples[variant].push(elapsed)
    }
  }
  let after = @sys.peak_resident_memory_bytes()
  println(
    "MLD packed trace generic/eager/weight-first us \{@debug.to_string(samples)} peak RSS bytes before/generic/all \{before}/\{after_old}/\{after}",
  )
}
