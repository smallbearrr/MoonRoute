// MoonRoute infrastructure, no OSRM source.

///|
// Bidirectional rings require several rounds. The first pair of arcs in
// each ring has equal merge keys but two different distance bit patterns.
fn filter_test_graph(count : Int32) -> ContractorGraph {
  let edges : Array[ContractorEdge] = []
  for i in 0..<count {
    let u = i.reinterpret_as_uint()
    let v = (i / 32 * 32 + (i + 1) % 32).reinterpret_as_uint()
    let data = unit_edge(u, true)
    for (source, target) in [(u, v), (v, u)] {
      edges.push({ source, target, data, })
      if i % 32 == 0 {
        edges.push({
          source,
          target,
          data: { ..data, distance: @base.to_alias(1.25F), },
        })
      }
    }
  }
  ContractorGraph::from_edges(count.reinterpret_as_uint(), edges[:])
}

///|
fn ring_filters(core_count : Int32, count : Int32) -> Array[Array[Bool]] {
  Array::makei(3, excluded => {
    Array::makei(count, i => i >= core_count || i / 32 % 3 != excluded)
  })
}

///|
fn initial_container(
  graph : ContractorGraph,
  core : Array[Bool],
  filters : Array[Array[Bool]],
) -> ContractedEdgeContainer {
  let edges : Array[@ch_data.QueryEdge] = to_edges(graph)
  edges.retain(e => {
    !(core[e.source.reinterpret_as_int()] && core[e.target.reinterpret_as_int()])
  })
  let container = ContractedEdgeContainer::new()
  container.insert(edges)
  for index, filter in filters {
    container.filter(filter, index)
  }
  container
}

///|
// Independent reference: construct, contract and merge every original filter.
fn contract_each_filter(
  shared_core : ContractorGraph,
  core : Array[Bool],
  filters : Array[Array[Bool]],
  container : ContractedEdgeContainer,
) -> Array[ContractTimings] raise @base.Exception {
  let timings = []
  for filter in filters {
    let graph = shared_core.filter(node => filter[node.reinterpret_as_int()])
    let contraction = Contraction::new(graph, core.copy(), core, 1.0)
    run_contractions([contraction], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
    timings.push(contraction.timings)
    old_merge(container, to_edges(graph))
  }
  timings
}

///|
fn check_filter_edges(
  actual : Array[@ch_data.QueryEdge],
  expected : Array[@ch_data.QueryEdge],
) -> Unit raise {
  assert_eq(actual.length(), expected.length())
  for i, edge in actual {
    // QueryEdge equality includes turn id, shortcut and both directions.
    assert_true(edge == expected[i])
    assert_eq(
      edge.data.distance.value().reinterpret_as_uint(),
      expected[i].data.distance.value().reinterpret_as_uint(),
    )
  }
}

///|
fn filter_work(timings : Array[ContractTimings], name : String) -> Int64 {
  timings.fold(init=0L, (sum, t) => sum + t.work.get(name).unwrap_or(0L))
}

///|
test "filtered cores reuse nonadjacent masks and release results on last merge" {
  let policy = @base.get_instance()
  let level = policy.get_level()
  defer policy.set_level(level)
  policy.set_level(LogDebug)
  for core_count in [96, 2112] {
    let count = core_count + 32
    let graph = filter_test_graph(count)
    let core = Array::makei(count, i => i < core_count)
    let shared_core = graph.filter(n => core[n.reinterpret_as_int()])
    assert_eq(core.filter(v => v).length(), core_count)
    assert_eq(core_count >= MIN_PARALLEL_FILTER_NODES, core_count == 2112)
    let masks = ring_filters(core_count, count)
    let a = masks[0]
    let b = masks[1]
    let c = masks[2]
    let other_a = a.copy()
    let other_b = b.copy()
    other_a[core_count] = false
    other_b[count - 1] = false
    assert_false(a == other_a)
    assert_false(b == other_b)
    assert_eq(a.filter(v => v).length(), b.filter(v => v).length())
    let repeated = [a, b, other_a, c, other_b, a.copy()]
    assert_eq(group_effective_filters(core, repeated).group_of, [
      0, 1, 0, 2, 1, 0,
    ])
    for
      (filters, live) in [
        ([], []),
        ([a], [0]),
        (masks, [0, 0, 0]),
        (repeated, [1, 2, 2, 2, 1, 0]),
      ] {
      let expected = initial_container(graph, core, filters)
      let reference = contract_each_filter(shared_core, core, filters, expected)
      assert_eq(reference.length(), filters.length())
      let reused = filters.length() == repeated.length()
      if reused {
        assert_true(reference[0].rounds > 1)
        assert_true(expected.edges.any(e => e.data.shortcut))
        assert_true(
          expected.edges.any(e => {
            e.source.reinterpret_as_int() < core_count &&
            e.data.distance.value() == 1.25F &&
            expected.edges.any(other => {
              edges_merge_equal(e, other) && other.data.distance.value() == 1.0F
            })
          }),
        )
        assert_false(
          expected.make_edge_filters()[0] == expected.make_edge_filters()[2],
        )
      }
      for workers in [1, 2, 4] {
        let actual = initial_container(graph, core, filters)
        let timings = []
        let retained = []
        let created_at_merge = []
        let mut peak_edges = 0
        contract_filtered_cores(
          shared_core,
          core,
          filters,
          actual,
          workers,
          on_contraction=t => timings.push(t),
          after_merge=cache => {
            created_at_merge.push(timings.length())
            let mut arrays = 0
            let mut edges = 0
            for entry in cache {
              if entry is Some(result) {
                arrays += 1
                edges += result.length()
              }
            }
            retained.push(arrays)
            peak_edges = peak_edges.max(edges)
          },
        )
        assert_eq(retained, live)
        if reused {
          if workers > 1 && core_count >= MIN_PARALLEL_FILTER_NODES {
            assert_eq(created_at_merge, [3, 3, 3, 3, 3, 3])
          } else {
            assert_eq(created_at_merge, [1, 2, 2, 3, 3, 3])
          }
        }
        assert_eq(peak_edges > 0, reused)
        assert_eq(timings.length(), if reused { 3 } else { filters.length() })
        for
          name in [
            "priority_calculations", "priority_arc_relaxations", "witness_arc_relaxations",
          ] {
          let old = filter_work(reference, name)
          let current = filter_work(timings, name)
          if reused {
            assert_true(current > 0 && current < old)
          } else {
            assert_eq(current, old)
          }
        }
        assert_eq(actual.index, expected.index)
        assert_eq(actual.index, filters.length())
        assert_true(actual.flags == expected.flags)
        assert_true(actual.make_edge_filters() == expected.make_edge_filters())
        check_filter_edges(actual.edges, expected.edges)
      }
    }
  }
}

///|
fn filter_archive(
  graph : @ch_data.QueryGraph,
  flags : Array[Array[Bool]],
) -> Bytes raise {
  let metric : @ch_data.ContractedMetric = {
    graph,
    edge_filter: @base.Vector::new(
      data=flags.map(bits => @base.Vector::new(data=bits)),
    ),
  }
  let path = "filtered_cores.osrm.hsgr"
  defer (@sys.fileio_remove(path) catch { _ => () })
  @ch_data.write_graph(path, { "duration": metric }, 42U)
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  reader.read_bytes(reader.get_size().to_int())
}

///|
test "excludable graph matches independent filter contractions across worker counts" {
  let count = 2880
  let graph = filter_test_graph(count)
  let masks = ring_filters(2112, count)
  let filters = [masks[0], masks[1], masks[0].copy(), masks[2], masks[1].copy()]
  let allowed = Array::makei(count, i => filters.all(mask => mask[i]))
  let shared = graph.filter(_ => true)
  let core = contract_graph(
    shared,
    node_is_contractible=allowed,
    core_factor=0.9F.to_double(),
  )
  // Only nodes allowed by every filter can have left the core here. The
  // direct core test supplies outside differences after inducing the graph.
  let core_size = core.filter(v => v).length()
  assert_true(core_size >= MIN_PARALLEL_FILTER_NODES && core_size < count)
  for i, in_core in core {
    if !in_core {
      assert_true(filters.all(mask => mask[i]))
    }
  }
  let groups = group_effective_filters(core, filters)
  assert_eq(groups.representatives.length(), 3)
  assert_eq(groups.group_of, [0, 1, 0, 2, 1])
  let expected = initial_container(shared, core, filters)
  let shared_core = shared.filter(n => core[n.reinterpret_as_int()])
  ignore(contract_each_filter(shared_core, core, filters, expected))
  let reference = make_query_graph(count.reinterpret_as_uint(), expected.edges)
  let expected_flags = expected.make_edge_filters()
  let archive = if @sys.vfs_enabled() {
    None
  } else {
    Some(filter_archive(reference, expected_flags))
  }
  for workers in [1, 2, 4, 12] {
    if !@sys.vfs_enabled() {
      assert_eq(@sys.spmd_worker_count(workers), workers)
    }
    let (actual, flags) = contract_excludable_graph(graph, filters, workers~)
    assert_true(flags == expected_flags)
    if archive is Some(bytes) {
      assert_true(filter_archive(actual, flags) == bytes)
    }
    assert_eq(actual.get_number_of_nodes(), count)
    assert_eq(actual.get_number_of_edges(), reference.get_number_of_edges())
    for node in 0U..<count.reinterpret_as_uint() {
      assert_eq(actual.begin_edges(node), reference.begin_edges(node))
      assert_eq(actual.end_edges(node), reference.end_edges(node))
      for e in actual.begin_edges(node)..<actual.end_edges(node) {
        let edge = @ch_data.QueryEdge::new(
          node,
          actual.get_target(e),
          actual.get_edge_data(e),
        )
        let other = @ch_data.QueryEdge::new(
          node,
          reference.get_target(e),
          reference.get_edge_data(e),
        )
        assert_true(edge == other)
        assert_eq(
          edge.data.distance.value().reinterpret_as_uint(),
          other.data.distance.value().reinterpret_as_uint(),
        )
      }
    }
  }
}
