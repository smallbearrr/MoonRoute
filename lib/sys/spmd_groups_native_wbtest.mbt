// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn group_test_crash() = "moonroute_fj_test_signal"

///|
extern "c" fn group_test_gone(pid : Int32) -> Bool = "moonroute_spmd_test_gone"

///|
extern "c" fn group_test_sigchld(mode : Int32) -> Bool = "moonroute_spmd_test_sigchld"

///|
test "group budgets include owners and count odd remainders" {
  let output = ForkJoinBuffer::new(3, 64)
  defer output.close()
  for budget in [1, 2, 3, 4, 7, 12] {
    let caller = shm_process_id()
    let mut called = false
    let completed = spmd_run_groups(3, budget, output, (group, scope, out) => {
      called = true
      let quota = scope.worker_count()
      assert_eq(quota, budget / 3 + (if group < budget % 3 { 1 } else { 0 }))
      assert_true(shm_process_id() != caller)
      assert_eq(spmd_worker_count(12), 1)
      assert_false(spmd_run(2, (_, _) => fail("nested public SPMD")))
      assert_false(
        spmd_run_groups(1, 2, out, (_, _, _) => ()) catch {
          _ => false
        },
      )
      let nested = ForkJoinBuffer::new(1, 4)
      defer nested.close()
      let mut nested_called = false
      assert_false(
        spmd_run_groups(1, 2, nested, (_, _, _) => nested_called = true),
      )
      assert_false(nested_called)
      out.set_int(group, quota)
      let peer = ForkJoinBuffer::new(2, 4)
      defer peer.close()
      let owner = shm_process_id()
      fork_join(2, peer, workers=2, (_, _, _) => {
        assert_eq(shm_process_id(), owner)
      })
      let round = scope.run((worker, barrier) => {
        assert_eq(scope.worker_count(), 0)
        assert_false(scope.run((_, _) => fail("reentered group")))
        out.set_int(group, shm_process_id(), offset=(worker + 1) * 4)
        assert_true(barrier.wait())
      })
      assert_true(round)
      assert_eq(scope.worker_count(), quota)
    })
    assert_false(called)
    if budget < 3 || operating_system() != 1 {
      assert_false(completed)
    } else {
      assert_true(completed)
      let pids : Array[Int32] = []
      for group in 0..<3 {
        let quota = output.get_int(group)
        for slot in 1..<=quota {
          let pid = output.get_int(group, offset=slot * 4)
          assert_true(pid > 0 && !pids.contains(pid))
          assert_true(group_test_gone(pid))
          pids.push(pid)
        }
      }
      assert_eq(pids.length(), budget)
    }
  }
}

///|
test "two group owners overlap within their budget" {
  guard operating_system() == 1 else { return }
  let output = ForkJoinBuffer::new(2, 4)
  let ready = ForkJoinBuffer::new(2, 4)
  defer output.close()
  defer ready.close()
  assert_true(
    spmd_run_groups(2, 2, output, (group, scope, out) => {
      assert_eq(scope.worker_count(), 1)
      ready.set_int(group, 1)
      let mut elapsed = 0
      while ready.get_int(1 - group) == 0 && elapsed < 1000 {
        sleep_millis(1)
        elapsed += 1
      }
      assert_eq(ready.get_int(1 - group), 1)
      assert_true(scope.run((_, barrier) => assert_true(barrier.wait())))
      out.set_int(group, 1)
    }),
  )
  assert_eq(output.get_int(0), 1)
  assert_eq(output.get_int(1), 1)
}

///|
test "group scope invalidates an escaped allowance and rejects another PID" {
  guard operating_system() == 1 else { return }
  let mut escaped : SpmdGroup? = None
  assert_true(
    spmd_start_groups(1, _ => {
      spmd_with_group(2, scope => {
        escaped = Some(scope)
        assert_eq(scope.worker_count(), 2)
        let pid = fork_join_spawn()
        if pid == 0 {
          let rejected = scope.worker_count() == 0 &&
            !scope.run((_, _) => fail("foreign PID entered the scope"))
          fork_join_exit(if rejected { 0 } else { 1 })
        }
        assert_true(pid > 0 && fork_join_wait(pid))
      })
      let scope = escaped.unwrap()
      assert_eq(scope.worker_count(), 0)
      assert_false(scope.run((_, _) => fail("escaped scope entered")))
    }),
  )
}

///|
test "failed SPMD groups retire their allowance before retry" {
  guard operating_system() == 1 else { return }
  let output = ForkJoinBuffer::new(1, 4)
  let pids = ForkJoinBuffer::new(3, 4)
  defer output.close()
  defer pids.close()
  for fault in 0..<5 {
    assert_true(
      spmd_run_groups(1, 3, output, (_, scope, out) => {
        let ok = scope.run((worker, barrier) => {
          pids.set_int(worker, shm_process_id())
          assert_true(barrier.wait())
          if fault == 0 && worker == 0 {
            raise @base.exception("owner callback failed")
          }
          if fault == 1 && worker == 1 {
            raise @base.exception("child callback failed")
          }
          if fault == 2 && worker == 1 {
            group_test_crash()
          }
          if fault == 3 && worker == 2 {
            barrier.abort()
          }
          if fault == 4 && worker == 0 {
            return
          }
          ignore(barrier.wait())
        }) catch {
          _ => false
        }
        assert_false(ok)
        assert_eq(scope.worker_count(), 0)
        assert_false(scope.run((_, _) => fail("retired group")))
        for worker in 1..<3 {
          assert_true(group_test_gone(pids.get_int(worker)))
        }
        out.set_int(0, fault + 1)
      }),
    )
    assert_eq(output.get_int(0), fault + 1)
  }
}

///|
test "abnormal group owner exit drains descendants before clearing results" {
  guard operating_system() == 1 else { return }
  let output = ForkJoinBuffer::new(2, 4)
  let seen = ForkJoinBuffer::new(4, 4)
  defer output.close()
  defer seen.close()
  let first = spmd_run_groups(2, 4, output, (index, scope, out) => {
    out.set_int(index, 99)
    ignore(
      scope.run((worker, barrier) => {
        seen.set_int(index * 2 + worker, shm_process_id())
        assert_true(barrier.wait())
        if index == 0 {
          if worker == 0 {
            group_test_crash()
          }
          sleep_millis(500)
          out.set_int(index, 111)
        }
      }),
    )
  })
  assert_false(first)
  for index in 0..<4 {
    let pid = seen.get_int(index)
    assert_true(pid > 0 && group_test_gone(pid))
  }
  for index in 0..<2 {
    assert_eq(output.get_int(index), 0)
    output.set_int(index, index + 5)
  }
  assert_true(
    spmd_run_groups(2, 4, output, (index, _, out) => {
      assert_eq(out.get_int(index), index + 5)
      out.set_int(index, index + 10)
    }),
  )
  assert_eq(output.get_int(0), 10)
  assert_eq(output.get_int(1), 11)
}

///|
test "partial launches and incompatible SIGCHLD release the batch" {
  guard operating_system() == 1 else { return }
  let pids : Array[Int32] = []
  let spawn = () => {
    if !pids.is_empty() {
      return -1
    }
    let pid = fork_join_spawn()
    if pid > 0 {
      pids.push(pid)
    }
    pid
  }
  assert_false(spmd_start_groups(2, _ => sleep_millis(500), spawn~))
  assert_eq(pids.length(), 1)
  assert_true(group_test_gone(pids[0]))
  pids.clear()
  assert_false(
    spmd_run_group_round(3, (_, barrier) => ignore(barrier.wait()), spawn~),
  )
  assert_eq(pids.length(), 1)
  assert_true(group_test_gone(pids[0]))
  let output = ForkJoinBuffer::new(2, 4)
  defer output.close()
  for mode in [1, 2, 3] {
    assert_true(group_test_sigchld(mode))
    let completed = spmd_run_groups(2, 4, output, (_, _, _) => {
      fail("incompatible SIGCHLD must decline before starting")
    })
    assert_true(group_test_sigchld(0))
    assert_false(completed)
  }
  assert_true(spmd_run_groups(2, 4, output, (_, _, _) => ()))
}

///|
test "group callback failure is collected once and invalid output cannot launch" {
  guard operating_system() == 1 else { return }
  let output = ForkJoinBuffer::new(2, 4)
  let seen = ForkJoinBuffer::new(2, 4)
  defer output.close()
  defer seen.close()
  assert_false(
    spmd_run_groups(2, 4, output, (index, _, out) => {
      seen.set_int(index, seen.get_int(index) + 1)
      out.set_int(index, 99)
      if index == 0 {
        raise @base.exception("owner failed")
      }
      sleep_millis(50)
    }),
  )
  for index in 0..<2 {
    assert_eq(output.get_int(index), 0)
    assert_eq(seen.get_int(index), 1)
  }
  let invalid = try {
    ignore(spmd_run_groups(3, 4, output, (_, _, _) => ()))
    false
  } catch {
    _ => true
  }
  assert_true(invalid)
  let overflow = try {
    ForkJoinBuffer::new(2, 2147483647).close()
    false
  } catch {
    _ => true
  }
  assert_true(overflow)
}
