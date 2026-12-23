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
  for workers in [2U, 4U] {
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
    )
    assert_eq(replayed, 8)
    assert_eq(seen, [0L, 1L, 2L, 3L, 4L, 5L, 6L, 7L])
    assert_true(pids.length() >= 2)
    assert_eq(pids.length(), workers.reinterpret_as_int())
    for _, ids in pids {
      assert_eq(ids.length(), 8 / workers.reinterpret_as_int())
      for index, id in ids {
        assert_eq(id, ids[0] + index.to_int64())
      }
    }
  }
}
