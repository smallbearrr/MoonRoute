// MoonRoute infrastructure, no OSRM source.

///|
fn spmd_test_contraction(count~ : UInt32 = 8192U) -> Contraction {
  let edges : Array[ContractorEdge] = []
  let mut seed = 0x5eed1234U
  for node in 0U..<count {
    for step in [1U, 3U, 7U] {
      seed = seed * 1664525U + 1013904223U
      if step > 1U && seed >> 30 == 0U {
        continue
      }
      let target = node / 32U * 32U + (node + step) % 32U
      let weight = (seed % 31U).reinterpret_as_int() + 1
      edges.push({
        source: node,
        target,
        data: ContractorEdgeData::new(
          @base.to_alias(weight),
          @base.to_alias(weight + 1),
          @base.to_alias(Float::from_int(weight) * 0.75F),
          1U,
          edges.length().reinterpret_as_uint(),
          false,
          true,
          true,
        ),
      })
    }
  }
  let length = count.reinterpret_as_int()
  Contraction::new(
    to_contractor_graph(count, edges[:]),
    Array::make(length, true),
    Array::make(length, true),
    0.9,
  )
}

///|
fn contraction_test_bytes(contraction : Contraction) -> Bytes {
  let graph = contraction.graph
  let node_count = graph.get_number_of_nodes()
  let bytes = @io.BufferWriter::new()
  bytes.write_from(node_count)
  for node in 0..<node_count {
    let id = node.reinterpret_as_uint()
    bytes.write_from(contraction.node_data.is_core[node])
    bytes.write_from(graph.get_out_degree(id))
    for edge in graph.begin_edges(id)..<graph.end_edges(id) {
      let index = edge.reinterpret_as_uint()
      let data = graph.get_edge_data(index)
      bytes.write_from(graph.get_target(index))
      bytes.write_from(data.weight.value())
      bytes.write_from(data.duration.value())
      bytes.write_from(data.distance.value().reinterpret_as_uint())
      bytes.write_from(data.id)
      bytes.write_from(data.original_edges)
      bytes.write_from(data.shortcut)
      bytes.write_from(data.forward)
      bytes.write_from(data.backward)
    }
  }
  bytes.get_buffer()
}

///|
test "persistent contraction matches sequential bytes with two and eight workers" {
  let expected = spmd_test_contraction()
  run_contractions([expected], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  let bytes = contraction_test_bytes(expected)
  for workers in [2, 3, 4, 8, 12] {
    let contraction = spmd_test_contraction()
    let seen = @sys.ForkJoinBuffer::new(workers, 4)
    defer seen.close()
    let mut failed = false
    run_contractions(
      [contraction],
      workers,
      DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
      after_worker_phase=worker => {
        // Each slot has one writer, and the parent reads after reaping.
        let count = seen.get_int(worker) catch { _ => 0 }
        seen.set_int(worker, count + 1) catch {
          _ => ()
        }
      },
      on_worker_failure=_ => failed = true,
    )
    assert_false(failed)
    for worker in 1..<workers {
      assert_true(seen.get_int(worker) >= 1)
    }
    assert_true(contraction_test_bytes(contraction) == bytes)
  }
}

///|
fn witness_range_fixture() -> Contraction {
  let edges : Array[ContractorEdge] = []
  for i in 0U..<3072U {
    let data = unit_edge(edges.length().reinterpret_as_uint(), true)
    edges.push({ source: 1024U + i, target: 1024U + (i + 1U) % 3072U, data, })
    let data = unit_edge(edges.length().reinterpret_as_uint(), true)
    edges.push({ source: i % 1024U, target: 1024U + i, data, })
  }
  new_round_contraction(to_contractor_graph(4096U, edges[:]))
}

///|
test "witness capacity retry and incomplete results preserve ordered shortcuts" {
  let policy = @base.get_instance()
  let level = policy.get_level()
  defer policy.set_level(level)
  policy.set_level(LogDebug)
  let expected = witness_range_fixture()
  update_priorities_serial({
    contraction: expected,
    nodes: expected.priorities_to_update,
  })
  let (expected_nodes, expected_edges) = contract_round_serial(expected)
  assert_eq(expected_nodes.length(), 1024)
  assert_eq(expected_edges.length(), 12288)
  guard @sys.spmd_worker_count(3) == 3 else { return }
  for incomplete in [false, true] {
    let actual = witness_range_fixture()
    let samples : Array[(String, Int32, Int32, Int64, Int64)] = []
    actual.timings.sample.val = Some((stage, worker, nodes, arcs, us) => {
      samples.push((stage, worker, nodes, arcs, us))
    })
    // Leave room for the priorities but force the shortcut result slots
    // to overflow. The parent can replay ranges after the join.
    let capacity = 4096 * 4
    let shared = @sys.ForkJoinBuffer::new(1, capacity + 3 * SPMD_WORKER_BYTES)
    defer shared.close()
    let mut failure = false
    let mut phases = 0
    let context : SpmdContractionContext = {
      shared,
      capacity,
      workers: 3,
      group: None,
      failed: false,
      after_worker_phase: worker => {
        if incomplete && worker == 1 {
          phases += 1
          if phases == 2 {
            let count = shared.get_int(0)
            let size = (capacity - SPMD_HEADER_BYTES - 4 * count) / 2
            shared.set_int(0, -2, offset=witness_slot(count, worker, size))
          }
        }
      },
      on_worker_failure: _ => failure = true,
    }
    let (nodes, edges, success) = spmd_contract_round(context, actual)
    assert_eq(success, !incomplete)
    assert_eq(failure, incomplete)
    if !incomplete {
      assert_true(
        actual.timings.work.get("witness_capacity_retries").unwrap_or(0L) > 0L,
      )
      assert_eq(actual.timings.parallel_rounds, 1)
      assert_true(
        actual.timings.work.get("witness_discarded_nodes").unwrap_or(0L) > 0L,
      )
      assert_true(
        actual.timings.work.get("witness_discarded_arcs").unwrap_or(0L) > 0L,
      )
      assert_true(
        samples.any(row => row.0 == "W-overflow" && row.2 > 0 && row.3 > 0L),
      )
      assert_true(
        samples.any(row => row.0 == "W-retry" && row.2 > 0 && row.3 > 0L),
      )
      assert_true(samples.any(row => row.0 == "W-wait"))
      assert_true(samples.any(row => row.0 == "exit-reap"))
    }
    assert_eq(nodes, expected_nodes)
    let serialize = (edges : Array[ContractorEdge]) => {
      let bytes = FixedArray::make(edges.length() * EDGE_RESULT_WIDTH, b'\x00')
      for index, edge in edges {
        write_shortcut(bytes, index * EDGE_RESULT_WIDTH, edge)
      }
      Bytes::from_array(bytes[:])
    }
    assert_eq(serialize(edges), serialize(expected_edges))
  }
}

///|
test "witness diagnostics separate computation encoding wait and reap" {
  let policy = @base.get_instance()
  let level = policy.get_level()
  defer policy.set_level(level)
  policy.set_level(LogDebug)
  let actual = witness_range_fixture()
  let capacity = 1024 * 1024
  let shared = @sys.ForkJoinBuffer::new(1, capacity + 3 * SPMD_WORKER_BYTES)
  defer shared.close()
  let owner_done = @sys.ForkJoinBuffer::new(1, 4)
  defer owner_done.close()
  let samples : Array[(String, Int32, Int32, Int64, Int64)] = []
  actual.timings.sample.val = Some((stage, worker, nodes, arcs, us) => {
    samples.push((stage, worker, nodes, arcs, us))
    if stage == "W" && worker == 0 {
      owner_done.set_int(0, 1) catch {
        _ => ()
      }
    }
  })
  let mut phases = 0
  let context : SpmdContractionContext = {
    shared,
    capacity,
    workers: 3,
    group: None,
    failed: false,
    after_worker_phase: worker => {
      if worker == 1 {
        phases += 1
        if phases == 2 {
          // Hold this child in the witness phase until the owner has
          // completed its search, then keep the completion barrier waiting.
          for _ in 0..<200 {
            if owner_done.get_int(0) == 1 {
              break
            }
            @sys.sleep_millis(5)
          }
          guard owner_done.get_int(0) == 1 else {
            raise @base.exception("owner witness did not finish")
          }
          @sys.sleep_millis(50)
        }
      }
    },
    on_worker_failure: _ => (),
  }
  let (_, _, success) = spmd_contract_round(context, actual)
  assert_true(success)
  assert_true(samples.any(row => row.0 == "W" && row.1 == 1 && row.2 > 0))
  assert_true(samples.any(row => row.0 == "W-encode" && row.1 == 1))
  assert_true(samples.any(row => row.0 == "W-wait" && row.4 >= 20000L))
  assert_true(samples.any(row => row.0 == "exit-reap"))
}

///|
test "small contraction uses serial fallback with a fresh neighbour cache" {
  let expected = spmd_test_contraction(count=128U)
  run_contractions([expected], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  let expected_bytes = contraction_test_bytes(expected)

  let actual = spmd_test_contraction(count=128U)
  run_contractions([actual], 8, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)

  assert_true(actual.timings.rounds > 1)
  assert_eq(actual.timings.parallel_rounds, 0)
  assert_true(actual.neighbour_cache is None)
  assert_true(contraction_test_bytes(actual) == expected_bytes)
}

///|
test "parallel rounds rebuild and release the neighbour cache" {
  let policy = @base.get_instance()
  let old_level = policy.get_level()
  let muted = policy.is_mute()
  defer {
    policy.set_level(old_level)
    if muted {
      policy.mute()
    }
  }
  policy.unmute()
  policy.set_level(LogDebug)
  let contraction = spmd_test_contraction()
  run_contractions([contraction], 8, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  assert_true(contraction.timings.rounds > 1)
  assert_true(contraction.timings.parallel_rounds > 1)
  // The final round does not need a snapshot. Each earlier range is read
  // once for deletion and once for priority propagation.
  let cached_nodes = contraction.timings.work.get("cache_nodes").unwrap_or(0L)
  let selected_nodes = contraction.timings.work
    .get("independent_nodes")
    .unwrap_or(0L)
  let cache_node_reads = contraction.timings.work
    .get("cache_node_reads")
    .unwrap_or(0L)
  let cache_edge_reads = contraction.timings.work
    .get("cache_edge_reads")
    .unwrap_or(0L)
  let unique_node_reads = contraction.timings.work
    .get("cache_unique_node_reads")
    .unwrap_or(0L)
  let unique_edge_reads = contraction.timings.work
    .get("cache_unique_edge_reads")
    .unwrap_or(0L)
  let rejected_nodes = contraction.timings.work
    .get("independent_rejected")
    .unwrap_or(0L)
  assert_true(cached_nodes > 0L)
  assert_true(cached_nodes < selected_nodes)
  assert_eq(cache_node_reads, cached_nodes * 2L)
  assert_true(cache_edge_reads > 0L)
  assert_eq(unique_node_reads, cached_nodes)
  assert_eq(cache_edge_reads, unique_edge_reads * 2L)
  assert_eq(
    unique_edge_reads,
    contraction.timings.work.get("cache_edges").unwrap_or(0L),
  )
  assert_true(rejected_nodes > 0L)
  let serial = spmd_test_contraction()
  run_contractions([serial], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  for
    key in [
      "priority_calculations", "priority_arc_relaxations", "witness_arc_relaxations",
    ] {
    let amount = serial.timings.work.get(key).unwrap()
    assert_true(amount > 0L)
    assert_eq(contraction.timings.work.get(key).unwrap(), amount)
  }
  assert_true(contraction.neighbour_cache is None)
}

///|
test "contraction resumes sequentially after a worker dies during round replay" {
  let expected = spmd_test_contraction()
  run_contractions([expected], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  let actual = spmd_test_contraction()
  let graph = actual.graph
  let worker_rounds = @sys.ForkJoinBuffer::new(1, 4)
  defer worker_rounds.close()
  let mut failed = false
  let mut failure_reason = ""
  run_contractions(
    [actual],
    8,
    DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
    after_worker_phase=worker => {
      if worker == 1 {
        let rounds = (worker_rounds.get_int(0) catch { _ => 0 }) + 1
        worker_rounds.set_int(0, rounds) catch {
          _ => ()
        }
        // The first priority and shortcut phases precede any graph edits.
        if rounds == 1 {
          raise @base.exception("simulated contraction worker failure")
        }
      }
    },
    on_worker_failure=reason => {
      failed = true
      failure_reason = reason
    },
  )
  assert_true(failed)
  assert_eq(failure_reason, "worker exited or barrier aborted")
  assert_true(worker_rounds.get_int(0) >= 1)
  assert_true(actual.timings.rounds > 1)
  assert_true(actual.neighbour_cache is None)
  assert_true(physical_equal(graph, actual.graph))
  assert_true(
    contraction_test_bytes(actual) == contraction_test_bytes(expected),
  )
}

///|
test "contraction reports the parent worker exception before serial retry" {
  let expected = spmd_test_contraction()
  run_contractions([expected], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  let actual = spmd_test_contraction()
  let mut failure_reason = ""
  run_contractions(
    [actual],
    8,
    DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
    after_worker_phase=worker => {
      if worker == 0 {
        raise @base.exception("simulated parent contraction failure")
      }
    },
    on_worker_failure=reason => failure_reason = reason,
  )
  assert_true(failure_reason.contains("simulated parent contraction failure"))
  assert_true(
    contraction_test_bytes(actual) == contraction_test_bytes(expected),
  )
}
