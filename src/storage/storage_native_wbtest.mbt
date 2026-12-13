// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/storage/storage.cpp

///|
test "storage copies archive data across shared memory chunks" {
  let path = "src/storage/.test-storage-copy-\{@sys.shm_process_id()}"
  let block_name = "/test/data"
  let size = 1048577
  let bytes = Bytes::makei(size, i => (i % 253).to_byte())
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  defer (@sys.fileio_remove(path) catch { _ => () })
  defer (writer.close() catch { _ => () })
  writer.write_element_count64(block_name, size.to_uint64())
  writer.write_bytes_entry(block_name, bytes)
  writer.finish()

  let layout = @io.ContiguousDataLayout::new()
  populate_layout_from_file(path, layout)
  let identifier = @sys.sysv_shmget(
    0,
    layout.get_size_of_layout().to_int64(),
    true,
  )
  defer (ignore(@sys.sysv_shm_remove(identifier)) catch { _ => () })
  let address = @sys.sysv_shmat(identifier, false)
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  let index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout, },
  ])
  StorageArchive::read(path, archive => {
    archive.copy_vector(index, block_name, 1UL)
  })
  let actual = Bytes::make(size, 0)
  @sys.shm_read(
    index.get_block_ptr(block_name).reinterpret_as_int64(),
    0,
    actual,
    size,
  )
  assert_true(actual == bytes)
}

///|
test "storage region acquisition can time out and retry" {
  let length = @sys.shm_sync_size().to_int64()
  let identifier = @sys.sysv_shmget(0, length, true)
  defer (ignore(@sys.sysv_shm_remove(identifier)) catch { _ => () })
  let address = @sys.sysv_shmat(identifier, false)
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  @sys.shm_mutex_init(address)
  let lock : MutexType = { mapping: { address, length, }, }
  lock.lock()
  assert_false(acquire_storage_region_mutex(lock, 0))
  lock.unlock()
  assert_true(acquire_storage_region_mutex(lock, 0))
  lock.unlock()
  assert_true(acquire_storage_region_mutex(lock, -1))
  lock.unlock()
}

///|
test "timed-out publication preserves shared region key reservations" {
  let directory = "src/storage/.test-storage-reservations-\{@sys.shm_process_id()}"
  let old_directory = @sys.fs_getenv("SHM_LOCK_DIR")
  @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))
  defer {
    for key in 0..<4 {
      @sys.fileio_remove(directory + "/osrm-\{key}.lock") catch {
        _ => ()
      }
    }
    ignore(@sys.fs_rmdir(directory))
    @sys.fs_setenv("SHM_LOCK_DIR", old_directory)
  }

  // Use an anonymous segment so the test cannot change a datastore's registry.
  let size = STORAGE_REGION_KEY_OFFSET + @io.MAX_SHM_KEYS
  let offset = data_offset(8)
  let length = (offset + size).to_int64()
  let identifier = @sys.sysv_shmget(0, length, true)
  defer (ignore(@sys.sysv_shm_remove(identifier)) catch { _ => () })
  let address = @sys.sysv_shmat(identifier, false)
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  @sys.shm_mutex_init(address)
  let view : SharedDataView = { mapping: { address, length, }, offset, size, }
  let monitor : SharedMonitor[@io.SharedRegionRegister] = {
    name: SharedMonitor::named(),
    view,
  }
  monitor.write_data(@io.SharedRegionRegister::new())
  let names = ["dataset/static", "dataset/updatable"]
  let layout = @io.ContiguousDataLayout::new()

  for attempt in 0..<2 {
    let register = monitor.read_data()
    let pending : Array[PendingStorageRegion] = []
    defer (for handle in pending {
      ignore(remove(handle.project)) catch {
        _ => ()
      }
      handle.memory.close() catch {
        _ => ()
      }
    })
    for name in names {
      pending.push(setup_storage_region(view, register, name, layout))
    }
    let retired = []
    if attempt == 0 {
      let lock = monitor.get_mutex()
      lock.lock()
      defer (lock.unlock() catch { _ => () })
      assert_eq(pending.map(handle => handle.project), [0, 1])
      assert_false(
        publish_storage_regions(monitor, register, pending, retired, 0),
      )
      assert_true(monitor.read_data().list().is_empty())
    } else {
      assert_eq(pending.map(handle => handle.project), [2, 3])
      assert_true(
        publish_storage_regions(monitor, register, pending, retired, 0),
      )
      let published = monitor.read_data()
      for i, name in names {
        let id = published.find(name)
        assert_true(id != @io.INVALID_REGION_ID)
        assert_eq(published.get_region(id).proj_id, (i + 2).to_uint16())
      }
    }
  }
}
