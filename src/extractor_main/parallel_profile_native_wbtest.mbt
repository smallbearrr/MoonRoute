// MoonRoute infrastructure, no OSRM source.

///|
test "PBF batches evaluate contiguous blocks in children and replay in input order" {
  let blocks = []
  for index in 0..<8 {
    let block = @osmium.Buffer::new()
    ignore(block.add_way(id=index.to_int64(), nodes=[]))
    blocks.push(block)
  }
  let parent = @sys.shm_process_id()
  for (workers, single_worker) in [(2U, false), (4U, false), (4U, true)] {
    let pids : Map[Int32, Array[Int64]] = Map([])
    let seen = []
    let next_read = @sys.ForkJoinBuffer::new(1, 4)
    defer next_read.close()
    let profile = BlockProfile::new(_ => {
      // The read-ahead callback releases the children. Waiting before decoding
      // the next batch would make them time out and replay in the parent.
      for _ in 0..<1000 {
        if next_read.get_int(0) == 1 {
          break
        }
        @sys.sleep_millis(1)
      }
      assert_eq(next_read.get_int(0), 1)
      let result = @profile_api.ExtractionWay::new()
      result.forward_speed = @sys.shm_process_id().to_double()
      ([result], [])
    })
    let (replayed, _) = process_pbf_batch(
      { blocks, jobs: Array::makei(8, index => index), },
      workers,
      profile,
      @profile_api.ScriptingEnvironmentState::new(),
      _ => fail("Expected element evaluation in child processes"),
      results => {
        let (way, result) = results.resulting_ways[0]
        let pid = result.forward_speed.to_int()
        assert_true(pid != parent)
        seen.push(way.id)
        pids.get_or_init(pid, () => []).push(way.id)
      },
      () => {
        next_read.set_int(0, 1)
        { blocks: [], jobs: [], }
      },
      None,
      None,
      single_worker~,
    )
    assert_eq(replayed, 8)
    assert_eq(seen, [0L, 1L, 2L, 3L, 4L, 5L, 6L, 7L])
    let expected_workers = if single_worker {
      assert_eq(pids.length(), 1)
      1
    } else {
      assert_true(pids.length() >= 2)
      assert_eq(pids.length(), workers.reinterpret_as_int())
      workers.reinterpret_as_int()
    }
    for _, ids in pids {
      assert_eq(ids.length(), 8 / expected_workers)
      for index, id in ids {
        assert_eq(id, ids[0] + index.to_int64())
      }
    }
  }
}

///|
test "PBF block replay joins workers before reporting a read-ahead error" {
  let blocks = Array::makei(6, index => {
    let block = @osmium.Buffer::new()
    ignore(block.add_way(id=(index + 1).to_int64(), nodes=[]))
    block
  })
  let parent = @sys.shm_process_id()
  let worker_progress = @sys.ForkJoinBuffer::new(1, 4)
  defer worker_progress.close()
  let profile = BlockProfile::new(buffer => {
    let id = buffer.ways()[0].id
    let result = @profile_api.ExtractionWay::new()
    result.forward_speed = @sys.shm_process_id().to_double()
    if id == 1L {
      // The second interval has already published block 4 when it starts 5.
      for _ in 0..<1000 {
        if worker_progress.get_int(0) == 1 {
          break
        }
        @sys.sleep_millis(1)
      }
      assert_eq(worker_progress.get_int(0), 1)
    } else if id == 2L {
      result.name = "x".repeat(BLOCK_RESULT_CAPACITY)
    } else if id == 3L {
      raise @base.exception("worker profile failed")
    } else if id == 5L {
      worker_progress.set_int(0, 1)
    }
    ([result], [])
  })
  let timing : BlockProfileTiming = Default::default()
  let seen : Array[(Int64, Int32)] = []
  let fallback = []
  try {
    ignore(
      process_pbf_batch(
        { blocks, jobs: Array::makei(6, index => index), },
        2U,
        profile,
        @profile_api.ScriptingEnvironmentState::new(),
        results => {
          let way = results.osmium_buffer.unwrap().ways()[0]
          fallback.push(way.id)
          let result = @profile_api.ExtractionWay::new()
          result.forward_speed = parent.to_double()
          results.resulting_ways.push((way, result))
        },
        results => {
          let (way, result) = results.resulting_ways[0]
          seen.push((way.id, result.forward_speed.to_int()))
        },
        () => raise @base.exception("next PBF block is invalid"),
        None,
        None,
        timing=Some(timing),
      ),
    )
    fail("expected the read-ahead error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "next PBF block is invalid")
    other => raise other
  }
  assert_eq(seen.map(entry => entry.0), [1L, 2L, 3L, 4L, 5L, 6L])
  assert_eq(fallback, [2L, 3L])
  assert_true(seen[0].1 != parent && seen[3].1 != parent)
  assert_true(seen[0].1 != seen[3].1)
  assert_eq(timing.completed_workers, 2)
  assert_eq(timing.worker_attempts, 6)
  assert_eq(timing.worker_results, 4)
  assert_eq(timing.parent_fallbacks, 2)
  assert_pbf_workers_reaped()
}

///|
test "a child exit discards ordinary PBF slots before the parent retries" {
  let blocks = Array::makei(4, index => {
    let block = @osmium.Buffer::new()
    ignore(block.add_way(id=index.to_int64(), nodes=[]))
    block
  })
  let profile = BlockProfile::new(buffer => {
    if buffer.ways()[0].id == 1L {
      @env.exit(1)
    }
    ([@profile_api.ExtractionWay::new()], [])
  })
  let fallback = []
  let seen = []
  let timing : BlockProfileTiming = Default::default()
  let (replayed, _) = process_pbf_batch(
    { blocks, jobs: [0, 1, 2, 3], },
    2U,
    profile,
    @profile_api.ScriptingEnvironmentState::new(),
    results => {
      let way = results.osmium_buffer.unwrap().ways()[0]
      fallback.push(way.id)
      results.resulting_ways.push((way, @profile_api.ExtractionWay::new()))
    },
    results => seen.push(results.resulting_ways[0].0.id),
    () => { blocks: [], jobs: [], },
    None,
    None,
    timing=Some(timing),
  )
  assert_eq(replayed, 0)
  assert_eq(fallback, [0L, 1L, 2L, 3L])
  assert_eq(seen, fallback)
  assert_eq(timing.completed_workers, 0)
  assert_eq(timing.worker_results, 0)
  assert_eq(timing.parent_fallbacks, 4)
  assert_pbf_workers_reaped()
}
