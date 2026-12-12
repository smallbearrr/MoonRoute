// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/process_memory_allocator.cpp

///|
test "process-local blocks remain readable and writable until close" {
  let dir = "src/engine_datafacade/.test-process-memory-\{@sys.shm_process_id()}"
  assert_eq(@sys.fs_mkdir(dir), 0)
  let disabled = [@base.ROUTE_GEOMETRY]
  let config = @storage.StorageConfig::from_path(
    dir + "/map",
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
    let path = config.get_path(suffix)
    created.push(path)
    write_process_input(path, suffix)
  }

  let allocator = @engine_datafacade.ProcessMemoryAllocator::new(config)
  defer allocator.close()
  let block_allocator : &@engine_datafacade.ContiguousBlockAllocator = allocator
  let index = @engine_datafacade.ContiguousBlockAllocator::get_index(
    block_allocator,
  )
  assert_true(physical_equal(index, allocator.get_index()))
  let name = "/common/timestamp"
  let address = index.get_block_ptr(name).reinterpret_as_int64()
  let length = index.get_block_size(name).to_int()
  let bytes = Bytes::make(length, 0)
  @sys.shm_read(address, 0, bytes, length)
  assert_eq(bytes, b"2026")
  @sys.shm_write(address, 0, b"2027", length)
  @sys.shm_read(address, 0, bytes, length)
  assert_eq(bytes, b"2027")
  allocator.close()
  allocator.close()
}

///|
fn write_process_input(path : String, suffix : String) -> Unit raise {
  match suffix {
    ".osrm.timestamp" => @model.write_timestamp(path, "2026")
    ".osrm.datasource_names" =>
      @model.write_datasources_file(path, @model.Datasources::new())
    ".osrm.properties" =>
      @model.write_profile_properties_file(
        path,
        @model.ProfileProperties::new(),
      )
    ".osrm.geometry" =>
      @model.write_segment_data_file(
        path,
        @model.SegmentDataContainerImpl::default(),
      )
    ".osrm.turn_weight_penalties" => @model.write_turn_weight_penalty(path, [])
    ".osrm.turn_duration_penalties" =>
      @model.write_turn_duration_penalty(path, [])
    ".osrm.maneuver_overrides" => @model.write_maneuver_overrides(path, [], [])
    ".osrm.nbg_nodes" =>
      @model.write_nodes(path, [], @model.PackedOSMIDs::new())
    ".osrm.ebg_nodes" =>
      @model.write_node_data(path, @model.EdgeBasedNodeDataContainer::new())
    ".osrm.ramIndex" => {
      let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
      defer (writer.close() catch { _ => () })
      @io.write_tar_bytes(writer, "/common/rtree/search_tree", b"")
      @io.write_tar_bytes(writer, "/common/rtree/search_tree_level_starts", b"")
      writer.finish()
    }
    ".osrm.fileIndex" => {
      let descriptor = @sys.fileio_open(path, true, true, false, true, false)
      defer @sys.fileio_close(descriptor)
      assert_eq(@sys.fileio_write(descriptor, b"x", 1L), 1L)
    }
    _ => fail("Unexpected input file \{suffix}")
  }
}
