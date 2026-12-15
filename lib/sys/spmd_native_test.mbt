// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn spmd_test_crash() = "moonroute_fj_test_signal"

///|
test "SPMD workers synchronize repeatedly through shared barrier state" {
  let shared = @sys.ForkJoinBuffer::new(4, 8)
  defer shared.close()
  let okay = @sys.spmd_run(4, (worker, barrier) => {
    for round in 0..<8 {
      shared.set_int(worker, worker * 100 + round)
      if !barrier.wait() {
        shared.set_int(worker, -1, offset=4)
        return
      }
      for index in 0..<4 {
        if shared.get_int(index) != index * 100 + round {
          shared.set_int(worker, -1, offset=4)
        }
      }
      if !barrier.wait() {
        shared.set_int(worker, -1, offset=4)
        return
      }
    }
  })
  assert_true(okay)
  for worker in 0..<4 {
    assert_eq(shared.get_int(worker, offset=4), 0)
  }
}

///|
test "SPMD worker failure aborts the parent barrier" {
  let mut parent_arrived = false
  let failed = @sys.spmd_run(3, (worker, barrier) => {
    if worker == 1 {
      spmd_test_crash()
    }
    let completed = barrier.wait()
    if worker == 0 {
      parent_arrived = true
      assert_false(completed)
    }
  })
  assert_false(failed)
  assert_true(parent_arrived)
}

///|
test "SPMD reports aborts that happen after the parent callback returns" {
  let okay = @sys.spmd_run(2, (worker, barrier) => {
    assert_true(barrier.wait())
    if worker == 1 {
      @sys.sleep_millis(100)
      barrier.abort()
    }
  })
  assert_false(okay)
}
