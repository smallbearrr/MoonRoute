// MoonRoute infrastructure, no OSRM source.

///|
fn make_exclusion_parity_config(
  algorithm : Algorithm,
  dataset : String,
) -> EngineConfig {
  let config = EngineConfig::new()
  config.storage_config = @storage.StorageConfig::from_path(dataset)
  config.use_shared_memory = false
  config.use_mmap = false
  config.algorithm = algorithm
  config
}

///|
fn parity_locations() -> Array[@geo.Coordinate] {
  [
    @geo.Coordinate::new(
      @geo.FixedLongitude(1000200),
      @geo.FixedLatitude(1000000),
    ),
    @geo.Coordinate::new(
      @geo.FixedLongitude(1004800),
      @geo.FixedLatitude(1000000),
    ),
  ]
}

///|
fn parity_result_bytes(result : @engine_api.ResultT) -> Bytes raise {
  match result {
    @engine_api.ResultT::JsonObject(object) => {
      let buffer = @buffer.Buffer()
      @json.render_bytes(buffer, object)
      buffer.to_bytes()
    }
    _ => raise @base.exception("expected JSON response")
  }
}

///|
fn route_bytes_for_exclusion(
  engine : &EngineInterface,
  excluded : Array[String],
) -> Bytes raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=parity_locations(),
    exclude=excluded,
  )
  let route = @engine_api.RouteParameters::new(base~, steps=true)
  let result = @ref.Ref(@engine_api.ResultT::JsonObject({ values: Map([]), }))
  assert_true(engine.route(route, result) is @base.Ok)
  parity_result_bytes(result.val)
}

///|
fn table_bytes_for_exclusion(
  engine : &EngineInterface,
  excluded : Array[String],
) -> Bytes raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=parity_locations(),
    exclude=excluded,
  )
  let table = @engine_api.TableParameters::new(base~, annotations=All)
  let result = @ref.Ref(@engine_api.ResultT::JsonObject({ values: Map([]), }))
  assert_true(engine.table(table, result) is @base.Ok)
  parity_result_bytes(result.val)
}

///|
fn[T : Hash] hash_segment_range(
  hash : Hasher,
  segments : @model.SegmentRange[T],
) -> Unit {
  hash.combine_int(segments.length())
  for value in segments.iter() {
    value.hash_combine(hash)
  }
}

///|
fn shared_segment_checksum(
  facade : &@engine_datafacade.BaseDataFacade,
  node_count : UInt32,
) -> Int32 {
  let hash = Hasher(seed=0)
  let visited : Map[UInt32, Unit] = Map([])
  for node in 0U..<node_count {
    let id = facade.get_geometry_index(node).id
    if !visited.contains(id) {
      visited[id] = ()
      hash.combine_uint(id)
      hash_segment_range(hash, facade.get_uncompressed_forward_geometry(id))
      hash_segment_range(hash, facade.get_uncompressed_reverse_geometry(id))
      hash_segment_range(hash, facade.get_uncompressed_forward_weights(id))
      hash_segment_range(hash, facade.get_uncompressed_reverse_weights(id))
      hash_segment_range(hash, facade.get_uncompressed_forward_durations(id))
      hash_segment_range(hash, facade.get_uncompressed_reverse_durations(id))
      hash_segment_range(hash, facade.get_uncompressed_forward_datasources(id))
      hash_segment_range(hash, facade.get_uncompressed_reverse_datasources(id))
    }
  }
  hash.finalize()
}

///|
fn mld_archive_snapshot(facade : MLDFacade, path : String) -> Bytes raise {
  let writer = @io.TarFileWriter::new(path, @io.HasNoFingerprint)
  errdefer (writer.close() catch { _ => () })
  let partition = @engine_datafacade.MLDAlgorithmDataFacade::get_multi_level_partition(
    facade,
  )
  let cells = @engine_datafacade.MLDAlgorithmDataFacade::get_cell_storage(
    facade,
  )
  let metric = @engine_datafacade.MLDAlgorithmDataFacade::get_cell_metric(
    facade,
  )
  @mld_data.write(writer, "partition", partition)
  @mld_data.write_cell_storage_view(writer, "cells", cells)
  @mld_data.write(writer, "metric", metric)
  writer.close()
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer reader.close()
  reader.read_bytes(reader.get_size().to_int())
}

///|
fn open_exclusion_fixture(directory : String) -> @io.TarFileReader raise {
  let encoded = exclusion_fixture_base64.replace_all(old="\n", new="")
  let compressed = Bytes::from_array(@engine_types.decode_base64(encoded)[:])
  let bytes = @inflate.gzip_decompress(compressed[:])
  let path = directory + "/fixture.tar"
  {
    let writer = @io.FileWriter::new(path, @io.HasNoFingerprint)
    defer writer.close()
    writer.write_bytes(bytes[:])
  }
  @io.TarFileReader::new(path, @io.HasNoFingerprint)
}

///|
fn[F] loaded_slots(factory : DataFacadeFactory[F]) -> Array[Int32] {
  let loaded = []
  for slot, facade in factory.facades {
    if facade is Some(_) {
      loaded.push(slot)
    }
  }
  loaded
}

///|
fn loaded_exclusion_slots(engine : Engine) -> Array[Int32] {
  let provider = match engine.backend {
    CH(provider, _) | MLD(provider, _) => provider
  }
  match provider {
    CHExternal(provider) => loaded_slots(provider.factory)
    CHImmutable(provider) => loaded_slots(provider.factory)
    MLDExternal(provider) => loaded_slots(provider.factory)
    MLDImmutable(provider) => loaded_slots(provider.factory)
    _ => []
  }
}

///|
test "shared exclusions preserve baseline route and table bytes for CH and MLD" {
  with_exclusion_fixture((algorithm, dataset_path, fixture, prefix) => {
    for use_mmap in [false, true] {
      let config = make_exclusion_parity_config(algorithm, dataset_path)
      config.use_mmap = use_mmap
      check_exclusion_parity(
        config,
        fixture,
        prefix,
        dataset_path + ".snapshot",
      )
    }
  })
}

///|
fn with_exclusion_fixture(
  check : (Algorithm, String, @io.TarFileReader, String) -> Unit raise,
) -> Unit raise {
  let algorithms = [(Algorithm::CH, "ch"), (Algorithm::MLD, "mld")]
  let directory = @sys.fs_absolute(".test-exclusion-\{@sys.shm_process_id()}")
  assert_eq(@sys.fs_mkdir(directory), 0)
  defer ignore(@sys.fs_rmdir(directory))
  defer (@sys.fileio_remove(directory + "/fixture.tar") catch { _ => () })
  let fixture = open_exclusion_fixture(directory)
  defer fixture.close()
  for (algorithm, dataset) in algorithms {
    let dataset_path = directory + "/" + dataset
    let written : Array[String] = []
    defer (for path in written {
      @sys.fileio_remove(path) catch {
        _ => ()
      }
    })
    let prefix = dataset + "/"
    for entry in fixture.list() {
      if entry.name.has_prefix(prefix) {
        let suffix = entry.name[prefix.length():].to_owned()
        if !suffix.has_prefix("route-") && !suffix.has_prefix("table-") {
          let path = dataset_path + ".osrm." + suffix
          let writer = @io.FileWriter::new(path, @io.HasNoFingerprint)
          written.push(path)
          defer writer.close()
          writer.write_bytes(fixture.read_entry_bytes(entry.name)[:])
        }
      }
    }
    check(algorithm, dataset_path, fixture, prefix)
  }
}

///|
fn check_exclusion_parity(
  config : EngineConfig,
  fixture : @io.TarFileReader,
  prefix : String,
  snapshot_path : String,
) -> Unit raise {
  let exclusions = [[], ["toll"], ["motorway"], ["ferry"]]
  let engine = Engine::new(config)
  defer engine.close()
  assert_eq(loaded_exclusion_slots(engine), [0])
  defer (@sys.fileio_remove(snapshot_path) catch { _ => () })
  let params = @engine_api.BaseParameters::new()
  let snapshot = () => {
    match engine.backend {
      CH(provider, _) => {
        guard ch_facade(provider, params) is Some(facade) else {
          fail("missing default CH facade")
        }
        (
          shared_segment_checksum(
            facade,
            facade.algorithm.get_number_of_nodes(),
          ),
          b"",
        )
      }
      MLD(provider, _) => {
        guard mld_facade(provider, params) is Some(facade) else {
          fail("missing default MLD facade")
        }
        (
          shared_segment_checksum(
            facade,
            facade.algorithm.get_number_of_nodes(),
          ),
          mld_archive_snapshot(facade, snapshot_path),
        )
      }
    }
  }
  let (segment_checksum, mld_archive) = snapshot()
  let mode = if config.use_mmap { "mmap-" } else { "" }
  let default_route = fixture.read_entry_bytes(prefix + "route-" + mode + "0")
  let default_table = fixture.read_entry_bytes(prefix + "table-" + mode + "0")
  let loaded = FixedArray::make(4, false)
  for slot in [0, 3, 1, 2, 0, 2, 1, 3] {
    let excluded = exclusions[slot]
    let expected_route = fixture.read_entry_bytes(
      prefix + "route-" + mode + slot.to_string(),
    )
    let expected_table = fixture.read_entry_bytes(
      prefix + "table-" + mode + slot.to_string(),
    )
    if slot != 0 {
      assert_false(expected_route == default_route)
      assert_false(expected_table == default_table)
    }
    assert_eq(route_bytes_for_exclusion(engine, excluded), expected_route)
    assert_eq(table_bytes_for_exclusion(engine, excluded), expected_table)
    loaded[slot] = true
    assert_eq(
      loaded_exclusion_slots(engine),
      [
        for index in 0..<4 if loaded[index] => index
      ],
    )
  }
  let (after_segment_checksum, after_mld_archive) = snapshot()
  assert_eq(after_segment_checksum, segment_checksum)
  assert_eq(after_mld_archive, mld_archive)
  // A fresh engine still has unloaded exclusions when it is closed.
  let closed = Engine::new(config)
  closed.close()
  try {
    ignore(route_bytes_for_exclusion(closed, ["toll"]))
    fail("expected a closed engine error")
  } catch {
    @base.Exception::Exception(message) =>
      assert_eq(message, "Engine is closed")
    error => raise error
  }
}
