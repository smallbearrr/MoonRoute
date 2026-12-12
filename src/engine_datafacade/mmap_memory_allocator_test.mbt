// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/mmap_memory_allocator.cpp

///|
test "mapped archives and separate UTF-8 R-tree paths back the index" {
  let dir = "src/engine_datafacade/.test-mmap-\{@sys.shm_process_id()}"
  assert_eq(@sys.fs_mkdir(dir), 0)
  let disabled = [@base.ROUTE_GEOMETRY]
  let config = @storage.StorageConfig::from_path(
    dir + "/map-é🚗",
    disabled_feature_datasets=disabled,
  )
  let created : Array[String] = []
  defer {
    for path in created {
      @sys.fileio_remove(path) catch {
        _ => ()
      }
    }
    ignore(@sys.fs_rmdir(dir))
  }
  for suffix in @storage.get_required_files(disabled) {
    if suffix == ".osrm.fileIndex" {
      continue
    }
    let path = config.get_path(suffix)
    let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
    created.push(path)
    defer (writer.close() catch { _ => () })
    let block = "/test/\{suffix}"
    writer.write_element_count64(block, 2UL)
    writer.write_bytes_entry(block, b"\x00\xff")
    writer.finish()
  }

  let area_path = config.get_path(".osrm.openareas.fileIndex")
  let descriptor = @sys.fileio_open(area_path, true, true, false, true, false)
  created.push(area_path)
  @sys.fileio_close(descriptor)

  let allocator = @engine_datafacade.MMapMemoryAllocator::new(config)
  defer (allocator.close() catch { _ => () })
  let block_allocator : &@engine_datafacade.ContiguousBlockAllocator = allocator
  let index = @engine_datafacade.ContiguousBlockAllocator::get_index(
    block_allocator,
  )
  assert_true(physical_equal(index, allocator.get_index()))
  let regular = "/common/rtree/file_index_path"
  let open_area = "/common/open_areas/rtree/file_index_path"
  assert_true(index.get_block_ptr(regular) != index.get_block_ptr(open_area))
  for
    (name, suffix) in [
      (regular, b"map-\xc3\xa9\xf0\x9f\x9a\x97.osrm.fileIndex\x00"),
      (open_area, b"map-\xc3\xa9\xf0\x9f\x9a\x97.osrm.openareas.fileIndex\x00"),
    ] {
    let path = read_mmap_block(index, name)
    assert_true(path.has_suffix(suffix))
  }
  for name in ["/test/.osrm.timestamp", "/test/.osrm.geometry"] {
    assert_eq(index.get_block_entries(name), 2UL)
    assert_eq(read_mmap_block(index, name), b"\x00\xff")
  }
  allocator.close()
  allocator.close()

  @sys.fileio_remove(area_path)
  let check_maps = @sys.fileio_platform() == @sys.Linux
  if check_maps {
    assert_false(has_geometry_mapping())
  }
  for _ in 0..<3 {
    let allocator = @engine_datafacade.MMapMemoryAllocator::new(config)
    defer (allocator.close() catch { _ => () })
    let index = allocator.get_index()
    if check_maps {
      assert_true(has_geometry_mapping())
    }
    assert_eq(index.list(open_area), [])
    assert_eq(read_mmap_block(index, "/test/.osrm.geometry"), b"\x00\xff")
    allocator.close()
    if check_maps {
      assert_false(has_geometry_mapping())
    }
  }

  // Fail while loading the final archive, after mapping the geometry file.
  let corrupt_path = config.get_path(".osrm.turn_duration_penalties")
  {
    let descriptor = @sys.fileio_open(
      corrupt_path, true, false, true, false, false,
    )
    defer @sys.fileio_close(descriptor)
    assert_eq(@sys.fileio_write(descriptor, b"x", 1L), 1L)
  }
  let constructed = try {
    let allocator = @engine_datafacade.MMapMemoryAllocator::new(config)
    allocator.close()
    true
  } catch {
    _ => false
  }
  assert_false(constructed)
  if check_maps {
    assert_false(has_geometry_mapping())
  }
}

///|
fn has_geometry_mapping() -> Bool raise {
  let descriptor = @sys.fileio_open(
    "/proc/self/maps", false, false, false, false, false,
  )
  defer @sys.fileio_close(descriptor)
  let buffer = Bytes::make(4096, 0)
  let mut maps = b""
  for ;; {
    let count = @sys.fileio_read(descriptor, buffer, 4096L).to_int()
    if count == 0 {
      break
    }
    maps = maps + buffer[:count].to_owned()
  }
  maps.find(b"/map-\xc3\xa9\xf0\x9f\x9a\x97.osrm.geometry\x0a") is Some(_)
}

///|
fn read_mmap_block(index : @io.SharedDataIndex, name : String) -> Bytes raise {
  let address = index.get_block_ptr(name).reinterpret_as_int64()
  let bytes = Bytes::make(index.get_block_size(name).to_int(), 0)
  @sys.shm_read(address, 0, bytes, bytes.length())
  bytes
}
