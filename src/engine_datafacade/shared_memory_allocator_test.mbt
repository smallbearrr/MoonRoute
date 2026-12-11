// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/shared_memory_allocator.cpp

///|
fn with_allocator_lock_dir(action : (String) -> Unit raise) -> Unit raise {
  let directory = "src/engine_datafacade/.test-shared-memory-\{@sys.shm_process_id()}"
  assert_eq(@sys.fs_mkdir(directory), 0)
  let old_path = @sys.fs_getenv("SHM_LOCK_DIR")
  defer {
    let _ = @sys.fs_rmdir(directory)
    @sys.fs_setenv("SHM_LOCK_DIR", old_path)
  }
  @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))
  action(directory)
}

///|
fn with_allocator_segment(
  directory : String,
  proj_id : @storage.ProjID,
  size : UInt64,
  action : (@storage.SharedMemory, Int32) -> Unit raise,
) -> Unit raise {
  let path = "\{directory}/osrm-\{proj_id}.lock"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let memory = @storage.make_shared_memory(proj_id, size~)
  defer {
    memory.close() catch {
      _ => ()
    }
    let _ = @storage.remove(proj_id) catch { _ => false }
  }
  let identifier = @sys.sysv_shmget(@sys.sysv_key(path, proj_id), 0L, false)
  action(memory, identifier)
}

///|
fn large_layout_buffer() -> Bytes {
  let layout = @io.ContiguousDataLayout::new()
  for i in 0..<128 {
    layout.set_block("block/\{i}", @io.Block::new(1UL, 1UL, 0UL))
  }
  let writer = @io.BufferWriter::new()
  @io.write(writer, layout)
  writer.get_buffer()
}

///|
test "grows the layout buffer and indexes the mapped payload" {
  let proj_id : @storage.ProjID = 51
  let serialized = large_layout_buffer()
  assert_true(serialized.length() > 4096)
  with_allocator_lock_dir(directory => {
    with_allocator_segment(directory, proj_id, 16384UL, (memory, id) => {
      @sys.shm_write(memory.ptr(), 0, serialized, serialized.length())
      let payload_offset = (serialized.length() + 63) / 64 * 64
      @sys.shm_write(memory.ptr(), payload_offset, b"x", 1)

      let allocator = @engine_datafacade.SharedMemoryAllocator::new([proj_id])
      defer (allocator.close() catch { _ => () })
      let owner : &@engine_datafacade.ContiguousBlockAllocator = allocator
      let index = @engine_datafacade.ContiguousBlockAllocator::get_index(owner)
      assert_true(physical_equal(index, allocator.get_index()))
      assert_eq(index.list("").length(), 128)
      assert_eq(index.get_block_entries("block/127"), 1UL)
      let address = index.get_block_ptr("block/0").to_int64()
      // The allocator uses a separate attachment at a different address.
      let payload = Bytes::make(1, 0)
      @sys.shm_read(address, 0, payload, 1)
      assert_eq(payload, b"x")
      assert_eq(@sys.sysv_shm_stat(id).1, 2L)

      allocator.close()
      assert_eq(@sys.sysv_shm_stat(id).1, 1L)
      allocator.close()
      assert_eq(@sys.sysv_shm_stat(id).1, 1L)
    })
  })
}

///|
test "truncated layout reports EOF and detaches all opened regions" {
  let good_proj_id : @storage.ProjID = 52
  let bad_proj_id : @storage.ProjID = 53
  let serialized = large_layout_buffer()
  let truncated = serialized[:serialized.length() - 1].to_owned()
  with_allocator_lock_dir(directory => {
    with_allocator_segment(directory, good_proj_id, 8UL, (_, good_id) => {
      with_allocator_segment(
        directory,
        bad_proj_id,
        truncated.length().to_uint64(),
        (memory, bad_id) => {
          @sys.shm_write(memory.ptr(), 0, truncated, truncated.length())
          try {
            let allocator = @engine_datafacade.SharedMemoryAllocator::new([
              good_proj_id, bad_proj_id,
            ])
            allocator.close()
            fail("expected a truncated layout error")
          } catch {
            @base.RuntimeError::RuntimeError(code, _) =>
              assert_eq(code.value(), @base.UnexpectedEndOfFile.value())
            error => raise error
          }
          assert_eq(@sys.sysv_shm_stat(good_id).1, 1L)
          assert_eq(@sys.sysv_shm_stat(bad_id).1, 1L)
        },
      )
    })
  })
}
