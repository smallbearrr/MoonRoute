// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/data_watchdog.hpp

///|
fn write_watchdog_test_region(
  project : @storage.ProjID,
  block : String,
  payload : Bytes,
) -> @storage.SharedMemory raise {
  let layout = @io.ContiguousDataLayout::new()
  layout.set_block(
    block,
    @io.Block::with_byte_size(1UL, payload.length().to_uint64()),
  )
  let writer = @io.BufferWriter::new()
  @io.write(writer, layout)
  let header = writer.get_buffer()
  let memory = @storage.make_shared_memory(
    project,
    size=header.length().to_uint64() + layout.get_size_of_layout(),
  )
  errdefer (memory.close() catch { _ => () })
  errdefer (ignore(@storage.remove(project)) catch { _ => () })
  @sys.shm_write(memory.ptr(), 0, header, header.length())
  let region = @storage.read_storage_region(memory)
  let index = @io.SharedDataIndex::new([region])
  let address = index.get_block_ptr(block).reinterpret_as_int64()
  @sys.shm_write(address, 0, payload, payload.length())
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
  let metric_block = "/ch/metrics/duration/exclude/0/value"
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
    ("/common/properties", @io.Bytewise::to_bytes(properties)),
    (metric_block, b"\x0B"),
    (metric_block, b"\x16"),
  ]
  for i, block in blocks {
    let project = (i + 1).to_uint16()
    let (name, payload) = block
    regions.push((project, write_watchdog_test_region(project, name, payload)))
  }
  let algorithm = watchdog_algorithm("ch")
  let build = (allocator : &@engine_datafacade.ContiguousBlockAllocator, _, _) => {
    let index = allocator.get_index()
    let address = index.get_block_ptr(metric_block).reinterpret_as_int64()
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
