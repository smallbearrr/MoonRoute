// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/storage/storage.cpp

///|
test "storage keeps the configuration it was constructed with" {
  let config = StorageConfig::from_path("original")
  let storage = Storage::new(config)
  config.io_config.use_default_output_names("changed")
  let layout = @io.TarDataLayout::new()
  assert_eq(
    storage.populate_layout_with_rtree(layout),
    @sys.fs_absolute("original.osrm.fileIndex"),
  )
}

///|
test "storage register round-trips the region and sparse project key bitmap" {
  let original = @io.SharedRegionRegister::new()
  let _ = original.reserve_key()
  let key = original.reserve_key()
  original.release_key(0)
  let id = original.register("dataset/static", key)
  original.get_region(id).timestamp = 42UL

  let encoded = SharedMonitorData::to_bytes(original)
  assert_eq(encoded.length(), 512 * 272 + 1024)
  assert_eq(encoded[:14].to_owned(), b"dataset/static")
  assert_eq(encoded.unsafe_read_uint64_le(256), 42UL)
  assert_eq(encoded[264:266].to_owned(), b"\x01\x00")
  assert_eq(encoded[512 * 272:512 * 272 + 3].to_owned(), b"\x00\x01\x00")
  let decoded : @io.SharedRegionRegister = SharedMonitorData::from_bytes(
    encoded[:],
  )
  assert_eq(SharedMonitorData::to_bytes(decoded), encoded)
  let region = decoded.get_region(decoded.find("dataset/static"))
  assert_eq(region.proj_id, key)
  assert_eq(region.timestamp, 42UL)
  assert_eq(decoded.reserve_key(), 0)
  assert_eq(decoded.reserve_key(), 2)
}

///|
test "storage reads archive block counts and offsets while skipping metadata" {
  let path = "storage-test-layout-\{@sys.shm_process_id()}"
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  defer (@sys.fileio_remove(path) catch { _ => () })
  defer (writer.close() catch { _ => () })
  writer.write_element_count64("/test/words", 2UL)
  writer.write_from("/test/words", [7U, 11U])
  writer.write_one("/test/extra.meta.note", 17U)
  writer.finish()

  let layout = @io.TarDataLayout::new()
  let storage = Storage::new(StorageConfig::from_path("unused"))
  storage.populate_layout(layout, [(false, path + "/child"), (true, path)])
  assert_eq(layout.list(""), ["/test/words"])
  let block = layout.get_block("/test/words")
  assert_eq(block.num_entries, 2UL)
  assert_eq(block.byte_size, 8UL)
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  reader.seek(block.offset.to_int64())
  let first : UInt32 = reader.read_one()
  assert_eq(first, 7U)
}

///|
test "storage leaf paths occupy separate zero-offset blocks sized in UTF-8 bytes" {
  let base = "storage-test-leaf-\{@sys.shm_process_id()}-é"
  let storage = Storage::new(StorageConfig::from_path(base))
  let layout = @io.TarDataLayout::new()
  let regular = storage.populate_layout_with_rtree(layout)
  assert_eq(regular, @sys.fs_absolute(base + ".osrm.fileIndex"))
  assert_eq(storage.populate_layout_with_open_area_rtree(layout), "")
  assert_false(layout.has_block(AREA_RTREE_FILE_INDEX))

  let area_leaf = base + ".osrm.openareas.fileIndex"
  ensure_lock_file(area_leaf)
  defer (@sys.fileio_remove(area_leaf) catch { _ => () })
  let area = storage.populate_layout_with_open_area_rtree(layout)
  assert_eq(area, @sys.fs_absolute(area_leaf))
  for item in [(RTREE_FILE_INDEX, regular), (AREA_RTREE_FILE_INDEX, area)] {
    let (name, path) = item
    let size = @utf8.encode(path).length().to_uint64() + 1UL
    assert_eq(layout.get_block(name), @io.Block::new(size, size, 0UL))
  }
}
