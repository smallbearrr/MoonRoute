// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/data_watchdog.hpp

///|
fn write_watchdog_test_region(
  project : @storage.ProjID,
  blocks : ArrayView[(String, Bytes)],
) -> @storage.SharedMemory raise {
  let layout = @io.ContiguousDataLayout::new()
  for (block, payload) in blocks {
    layout.set_block(
      block,
      @io.Block::with_byte_size(1UL, payload.length().to_uint64()),
    )
  }
  let memory = create_watchdog_test_region(project, layout)
  errdefer (memory.close() catch { _ => () })
  errdefer (ignore(@storage.remove(project)) catch { _ => () })
  let region = @storage.read_storage_region(memory)
  let index = @io.SharedDataIndex::new([region])
  for (block, payload) in blocks {
    let address = index.get_block_ptr(block).reinterpret_as_int64()
    @sys.shm_write(address, 0, payload, payload.length())
  }
  memory
}

///|
fn create_watchdog_test_region(
  project : @storage.ProjID,
  layout : @io.ContiguousDataLayout,
) -> @storage.SharedMemory raise {
  let writer = @io.BufferWriter::new()
  @io.write(writer, layout)
  let header = writer.get_buffer()
  let memory = @storage.make_shared_memory(
    project,
    size=header.length().to_uint64() + layout.get_size_of_layout(),
  )
  @sys.shm_write(memory.ptr(), 0, header, header.length())
  memory
}

///|
test "timestamp changes replace the facade and a failed reload can be retried" {
  let directory = "src/engine_main/.test-watchdog-\{@sys.shm_process_id()}"
  assert_eq(@sys.fs_mkdir(directory), 0)
  let previous_dir = @sys.fs_getenv("SHM_LOCK_DIR")
  @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))
  defer {
    for project in 1..<=3 {
      @sys.fileio_remove("\{directory}/osrm-\{project}.lock") catch {
        _ => ()
      }
    }
    ignore(@sys.fs_rmdir(directory))
    @sys.fs_setenv("SHM_LOCK_DIR", previous_dir)
  }

  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("duration")
  properties.set_class_name(0, "toll")
  properties.set_excludable_classes(1, 1)
  let metric_block = "/ch/metrics/duration/exclude/0/value"
  let exclude_block = "/ch/metrics/duration/exclude/1/value"
  let regions : Array[(@storage.ProjID, @storage.SharedMemory)] = []
  defer (for (project, memory) in regions {
    ignore(@storage.remove(project)) catch {
      _ => ()
    }
    memory.close() catch {
      _ => ()
    }
  })
  let blocks = [
    [("/common/properties", @io.Bytewise::to_bytes(properties))],
    [(metric_block, b"\x0B"), (exclude_block, b"\x0C")],
    [(metric_block, b"\x16"), (exclude_block, b"\x17")],
  ]
  for i, region_blocks in blocks {
    let project = (i + 1).to_uint16()
    regions.push(
      (project, write_watchdog_test_region(project, region_blocks[:])),
    )
  }
  let algorithm = watchdog_algorithm("ch")
  let caches : Array[@engine_datafacade.FacadeDataCache] = []
  let mut fail_exclusion_once = true
  let build = (
    allocator : &@engine_datafacade.ContiguousBlockAllocator,
    _,
    slot,
  ) => {
    guard allocator.get_facade_cache() is Some(cache) else {
      fail("missing dataset cache")
    }
    if slot == 0 {
      if caches.last() is Some(previous) {
        assert_false(physical_equal(cache, previous))
      }
      caches.push(cache)
    } else {
      assert_true(physical_equal(cache, caches[caches.length() - 1]))
      if fail_exclusion_once {
        fail_exclusion_once = false
        raise @base.exception("fixture exclusion build failure")
      }
    }
    let index = allocator.get_index()
    let block = if slot == 0 { metric_block } else { exclude_block }
    assert_true(slot == 0 || slot == 1)
    let address = index.get_block_ptr(block).reinterpret_as_int64()
    let value = Bytes::make(1, 0)
    @sys.shm_read(address, 0, value, 1)
    value[0]
  }
  let static_region = @io.SharedRegion::new("dataset/static", 1UL, 1)
  let original_metric = @io.SharedRegion::new("dataset/updatable", 1UL, 2)
  let current = WatchdogData::new(
    static_region, original_metric, algorithm, build,
  )
  let base_params = @engine_api.BaseParameters::new()
  let tile_params : @engine_api.TileParameters = { x: 0U, y: 0U, z: 0U, }
  assert_eq(current.factory.get(base_params), Some(b'\x0B'))
  let excluded = @engine_api.BaseParameters::new(exclude=["toll"])
  assert_eq(current.factory.get(excluded), None)
  assert_eq(loaded_slots(current.factory), [0])
  assert_eq(current.factory.get(excluded), Some(b'\x0C'))
  assert_true(
    physical_equal(
      current.update(static_region, original_metric, algorithm, build),
      current,
    ),
  )

  let next_metric = @io.SharedRegion::new("dataset/updatable", 2UL, 3)
  try {
    ignore(
      current.update(static_region, next_metric, algorithm, (_, _, _) => {
        raise @base.exception("fixture build failure")
      }),
    )
    fail("expected the reload error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "fixture build failure")
    error => raise error
  }
  let updated = current.update(static_region, next_metric, algorithm, build)
  assert_eq(updated.factory.get(base_params), Some(b'\x16'))
  assert_eq(updated.factory.get(excluded), Some(b'\x17'))
  assert_eq(updated.factory.get_tile(tile_params), Some(b'\x16'))
  assert_eq(current.factory.get(base_params), Some(b'\x0B'))
  let next_static = @io.SharedRegion::new("dataset/static", 2UL, 1)
  let static_reload = updated.update(next_static, next_metric, algorithm, build)
  assert_false(physical_equal(static_reload, updated))
  assert_eq(static_reload.factory.get(base_params), Some(b'\x16'))
  for (project, _) in regions {
    let key = @sys.sysv_key("\{directory}/osrm-\{project}.lock", project)
    let id = @sys.sysv_shmget(key, 0L, false)
    assert_eq(@sys.sysv_shm_stat(id).1, 1L)
  }
}

///|
test "watchdog reloads only exclusion data on the first request for a slot" {
  with_exclusion_fixture((algorithm, dataset_path, _, _) => {
    let old_dir = @sys.fs_getenv("SHM_LOCK_DIR")
    let directory = dataset_path + ".locks"
    assert_eq(@sys.fs_mkdir(directory), 0)
    @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))
    defer {
      for project in 1..<=2 {
        @sys.fileio_remove("\{directory}/osrm-\{project}.lock") catch {
          _ => ()
        }
      }
      ignore(@sys.fs_rmdir(directory))
      @sys.fs_setenv("SHM_LOCK_DIR", old_dir)
    }
    let storage = @storage.Storage::new(
      @storage.StorageConfig::from_path(dataset_path),
    )
    let static_layout = @io.ContiguousDataLayout::new()
    let metric_layout = @io.ContiguousDataLayout::new()
    ignore(storage.populate_layout_with_rtree(static_layout))
    storage.populate_layout(static_layout, storage.get_static_files()[:])
    storage.populate_layout(metric_layout, storage.get_updatable_files()[:])
    let static_memory = create_watchdog_test_region(1, static_layout)
    defer static_memory.close()
    defer ignore(@storage.remove(1))
    let metric_memory = create_watchdog_test_region(2, metric_layout)
    defer metric_memory.close()
    defer ignore(@storage.remove(2))
    let index = @io.SharedDataIndex::new([
      @storage.read_storage_region(static_memory),
      @storage.read_storage_region(metric_memory),
    ])
    storage.populate_static_data(index)
    storage.populate_updatable_data(index)
    match algorithm {
      CH =>
        check_watching_exclusion(
          index,
          watchdog_algorithm("ch"),
          @engine_datafacade.ContiguousInternalMemoryDataFacade::new_ch,
        )
      MLD =>
        check_watching_exclusion(
          index,
          watchdog_algorithm("mld"),
          @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld,
        )
    }
  })
}

///|
fn[
  F : @engine_datafacade.BaseDataFacade + @engine_datafacade.AlgorithmDataFacade,
] check_watching_exclusion(
  index : @io.SharedDataIndex,
  algorithm : @engine_types.Algorithm,
  build : (&@engine_datafacade.ContiguousBlockAllocator, String, Int32) -> F raise,
) -> Unit raise {
  let data = WatchdogData::new(
    @io.SharedRegion::new("fixture/static", 1UL, 1),
    @io.SharedRegion::new("fixture/updatable", 1UL, 2),
    algorithm,
    build,
  )
  let params = @engine_api.BaseParameters::new()
  let toll = @engine_api.BaseParameters::new(exclude=["toll"])
  assert_eq(loaded_slots(data.factory), [0])
  guard data.factory.get_or_raise(params) is Some(default_facade) else {
    fail("missing default facade")
  }
  let edge_count = default_facade.get_number_of_edges()
  assert_true(edge_count > 0U)
  // A reload would read the emptied leaf path and the invalid edge count.
  let path = index.get_block_ptr("/common/rtree/file_index_path")
  @sys.shm_write(path.reinterpret_as_int64(), 0, b"\x00", 1)
  let graph_nodes = if @engine_types.identifier(algorithm) == "ch" {
    guard index.list("/ch/metrics/") is [metric] else {
      fail("expected one CH metric")
    }
    metric + "/contracted_graph/node_array"
  } else {
    "/mld/multilevelgraph/node_array"
  }
  let address = index.get_block_ptr(graph_nodes).reinterpret_as_int64()
  let offset = index.get_block_size(graph_nodes).to_int() - 4
  @sys.shm_write(address, offset, b"\xFF\xFF\xFF\xFF", 4)
  guard data.factory.get_or_raise(toll) is Some(excluded) else {
    fail("missing toll facade")
  }
  assert_eq(loaded_slots(data.factory), [0, 1])
  assert_eq(excluded.get_number_of_edges(), edge_count)
}
