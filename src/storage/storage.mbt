// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/storage.hpp, src/storage/storage.cpp
// Original copyright notice retained below.
//
// Copyright (c) 2017, Project OSRM contributors
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
// Redistributions of source code must retain the above copyright notice, this list
// of conditions and the following disclaimer.
// Redistributions in binary form must reproduce the above copyright notice, this
// list of conditions and the following disclaimer in the documentation and/or
// other materials provided with the distribution.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
// ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
// ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
pub struct Storage {
  priv config : StorageConfig
}

///|
pub fn Storage::new(config : StorageConfig) -> Storage {
  { config: { io_config: config.io_config.copy(), }, }
}

///|
pub fn populate_layout_from_file(
  path : String,
  layout : &@io.BaseDataLayout,
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  for entry in reader.list() {
    if entry.name.find(".meta") is None {
      let count = reader.read_element_count64(entry.name)
      layout.set_block(
        entry.name,
        @io.Block::new(
          count,
          entry.size.reinterpret_as_uint64(),
          entry.offset.reinterpret_as_uint64(),
        ),
      )
    }
  }
}

///|
fn storage_path_exists(path : String) -> Bool raise {
  match @sys.fs_path_status(path) {
    0 => true
    -2 | -20 => false
    status =>
      raise @base.exception("Cannot check path '\{path}' (errno \{(-status)})")
  }
}

///|
fn Storage::resolve_input_files(
  self : Storage,
  files : ArrayView[(Bool, String)],
) -> Array[(Bool, String)] raise {
  let paths = files.map(file => {
    let (required, suffix) = file
    (required, self.config.get_path(suffix))
  })
  for file in paths {
    let (required, path) = file
    if required && !storage_path_exists(path) {
      raise @base.exception("Could not find required file(s): " + path)
    }
  }
  paths
}

///|
pub fn Storage::get_static_files(self : Storage) -> Array[(Bool, String)] raise {
  let files = [
    (false, ".osrm.cells"),
    (false, ".osrm.partition"),
    (false, ".osrm.openareas"),
    (false, ".osrm.openareas.ramIndex"),
    (true, ".osrm.ebg_nodes"),
    (true, ".osrm.maneuver_overrides"),
    (true, ".osrm.nbg_nodes"),
    (true, ".osrm.ramIndex"),
    (true, ".osrm.properties"),
    (true, ".osrm.timestamp"),
  ]
  for
    suffix in [
      ".osrm.edges", ".osrm.names", ".osrm.icd", ".osrm.tls", ".osrm.tld",
    ] {
    if self.config.is_required_configured_input(suffix) {
      files.push((true, suffix))
    }
  }
  self.resolve_input_files(files[:])
}

///|
pub fn Storage::get_updatable_files(
  self : Storage,
) -> Array[(Bool, String)] raise {
  self.resolve_input_files([
    (false, ".osrm.mldgr"),
    (false, ".osrm.cell_metrics"),
    (false, ".osrm.hsgr"),
    (true, ".osrm.datasource_names"),
    (true, ".osrm.geometry"),
    (true, ".osrm.turn_weight_penalties"),
    (true, ".osrm.turn_duration_penalties"),
  ])
}

///|
pub fn Storage::populate_layout(
  _self : Storage,
  layout : &@io.BaseDataLayout,
  files : ArrayView[(Bool, String)],
) -> Unit raise {
  for file in files {
    let (_, path) = file
    if storage_path_exists(path) {
      populate_layout_from_file(path, layout)
    }
  }
}

///|
const RTREE_FILE_INDEX : String = "/common/rtree/file_index_path"

///|
const AREA_RTREE_FILE_INDEX : String = "/common/open_areas/rtree/file_index_path"

///|
fn set_leaf_path_block(
  layout : &@io.BaseDataLayout,
  name : String,
  path : String,
) -> String raise {
  let absolute = @sys.fs_absolute(path)
  let size = @utf8.encode(absolute).length().to_uint64() + 1UL
  layout.set_block(name, @io.Block::with_byte_size(size, size))
  absolute
}

///|
pub fn Storage::populate_layout_with_rtree(
  self : Storage,
  layout : &@io.BaseDataLayout,
) -> String raise {
  set_leaf_path_block(
    layout,
    RTREE_FILE_INDEX,
    self.config.get_path(".osrm.fileIndex"),
  )
}

///|
pub fn Storage::populate_layout_with_open_area_rtree(
  self : Storage,
  layout : &@io.BaseDataLayout,
) -> String raise {
  let path = self.config.get_path(".osrm.openareas.fileIndex")
  if !storage_path_exists(path) {
    return ""
  }
  set_leaf_path_block(layout, AREA_RTREE_FILE_INDEX, path)
}

///|
priv struct StorageArchive {
  header : @io.TarFileReader
  data : @io.FileReader
  entries : Map[String, @io.FileEntry]
}

///|
fn StorageArchive::read(
  path : String,
  load : (StorageArchive) -> Unit raise,
) -> Unit raise {
  let header = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (header.close() catch { _ => () })
  let data = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer (data.close() catch { _ => () })
  let entries = Map([])
  for entry in header.list() {
    entries[entry.name] = entry
  }
  load({ header, data, entries, })
}

///|
fn StorageArchive::copy_block(
  self : StorageArchive,
  index : @io.SharedDataIndex,
  name : String,
  byte_count : UInt64,
) -> Unit raise {
  let address = index.get_block_ptr(name).reinterpret_as_int64()
  let entry = match self.entries.get(name) {
    Some(entry) => entry
    None => {
      // Keep the archive reader's missing-entry error.
      ignore(self.header.read_entry_bytes(name))
      raise @base.exception("Missing archive block " + name)
    }
  }
  if byte_count != entry.size.reinterpret_as_uint64() ||
    byte_count != index.get_block_size(name) {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      name + ": Datatype size does not match file size.",
    )
  }
  // The block already uses its in-memory encoding. Copy in bounded chunks
  // because a shared block can exceed the capacity of a managed byte array.
  self.data.seek(entry.offset)
  for offset = 0L; offset < entry.size; {
    let length = (entry.size - offset).min(1048576L).to_int()
    let bytes = self.data.read_bytes(length)
    @sys.shm_write(address + offset, 0, bytes, length)
    continue offset + length.to_int64()
  }
}

///|
fn StorageArchive::copy_vector(
  self : StorageArchive,
  index : @io.SharedDataIndex,
  name : String,
  width : UInt64,
) -> Unit raise {
  let count = self.header.read_element_count64(name)
  if count != index.get_block_entries(name) ||
    count > 0xffffffffffffffffUL / width {
    raise @base.exception("Invalid block size for " + name)
  }
  self.copy_block(index, name, count * width)
}

///|
fn StorageArchive::copy_flags(
  self : StorageArchive,
  index : @io.SharedDataIndex,
  name : String,
) -> Unit raise {
  let count = self.header.read_element_count64(name)
  if count != index.get_block_entries(name) {
    raise @base.exception("Invalid block size for " + name)
  }
  let words = count / 64UL + (if count % 64UL == 0UL { 0UL } else { 1UL })
  self.copy_block(index, name, words * 8UL)
}

///|
fn StorageArchive::copy_vectors(
  self : StorageArchive,
  index : @io.SharedDataIndex,
  prefix : String,
  blocks : ArrayView[(String, UInt64)],
) -> Unit raise {
  for block in blocks {
    let (suffix, width) = block
    self.copy_vector(index, prefix + suffix, width)
  }
}

///|
fn Storage::copy_archive_vectors(
  self : Storage,
  index : @io.SharedDataIndex,
  suffix : String,
  prefix : String,
  blocks : ArrayView[(String, UInt64)],
) -> Unit raise {
  StorageArchive::read(self.config.get_path(suffix), archive => {
    archive.copy_vectors(index, prefix, blocks)
  })
}

///|
fn[T : @io.Bytewise] storage_record_width(_type : T?) -> UInt64 {
  T::byte_width().to_uint64()
}

///|
fn write_leaf_path(
  index : @io.SharedDataIndex,
  name : String,
  path : String,
) -> Unit raise {
  let address = index.get_block_ptr(name).reinterpret_as_int64()
  let size = index.get_block_size(name)
  let bytes = @utf8.encode(path)
  guard size > bytes.length().to_uint64() && size <= 2147483647UL else {
    raise @base.exception("Invalid leaf path block " + name)
  }
  let terminated = bytes + Bytes::make(size.to_int() - bytes.length(), 0)
  @sys.shm_write(address, 0, terminated, terminated.length())
}

///|
fn check_leaf_file(path : String) -> Unit raise {
  if !storage_path_exists(path) {
    raise @base.exception(
      "Could not load " + path + "Does the leaf file exist?",
    )
  }
  // Datastore only publishes the path. The leaf data remains in its own file.
  let file = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer (file.close() catch { _ => () })
  if file.get_size() == 0L {
    raise @base.exception("File \{path} mapping failed: empty file")
  }
}

///|
pub fn Storage::populate_static_data(
  self : Storage,
  index : @io.SharedDataIndex,
) -> Unit raise {
  let leaf = @sys.fs_absolute(self.config.get_path(".osrm.fileIndex"))
  write_leaf_path(index, RTREE_FILE_INDEX, leaf)
  let area_path = self.config.get_path(".osrm.openareas.fileIndex")
  let area_leaf = if storage_path_exists(area_path) {
    let absolute = @sys.fs_absolute(area_path)
    write_leaf_path(index, AREA_RTREE_FILE_INDEX, absolute)
    absolute
  } else {
    ""
  }

  self.copy_archive_vectors(index, ".osrm.timestamp", "/common", [
    ("/timestamp", 1UL),
  ])
  let lanes = "/common/turn_lanes"
  if self.config.is_required_configured_input(".osrm.tld") {
    self.copy_archive_vectors(index, ".osrm.tld", lanes, [("/data", 4UL)])
  }
  if self.config.is_required_configured_input(".osrm.tls") {
    self.copy_archive_vectors(index, ".osrm.tls", lanes, [
      ("/offsets", 4UL),
      ("/masks", 2UL),
    ])
  }
  if self.config.is_required_configured_input(".osrm.icd") {
    StorageArchive::read(self.config.get_path(".osrm.icd"), archive => {
      let prefix = "/common/intersection_bearings"
      let _ : UInt32 = archive.header.read_one(
        prefix + "/class_id_to_ranges/sum_lengths.meta",
      )
      archive.copy_vectors(index, prefix, [
        ("/class_id_to_ranges/block_offsets", 4UL),
        ("/class_id_to_ranges/diff_blocks", 16UL),
        ("/bearing_values", 2UL),
        ("/node_to_class_id", 4UL),
      ])
      archive.copy_vector(
        index,
        "/common/entry_classes",
        storage_record_width((None : @model.EntryClass?)),
      )
    })
  }
  if self.config.is_required_configured_input(".osrm.names") {
    self.copy_archive_vectors(index, ".osrm.names", "/common/names", [
      ("/blocks", 8UL),
      ("/values", 1UL),
    ])
  }
  if self.config.is_required_configured_input(".osrm.edges") {
    StorageArchive::read(self.config.get_path(".osrm.edges"), archive => {
      archive.copy_block(index, "/common/connectivity_checksum", 4UL)
      archive.copy_vectors(index, "/common/turn_data", [
        ("/lane_data_ids", 2UL),
        ("/turn_instructions", 1UL),
        ("/entry_class_ids", 2UL),
        ("/pre_turn_bearings", 1UL),
        ("/post_turn_bearings", 1UL),
      ])
    })
  }
  self.copy_archive_vectors(index, ".osrm.ebg_nodes", "/common/ebg_node_data", [
    ("/nodes", storage_record_width((None : @model.EdgeBasedNode?))),
    (
      "/annotations",
      storage_record_width((None : @model.NodeBasedEdgeAnnotation?)),
    ),
  ])
  StorageArchive::read(self.config.get_path(".osrm.nbg_nodes"), archive => {
    let prefix = "/common/nbn_data"
    archive.copy_vector(index, prefix + "/coordinates", 8UL)
    let _ : UInt64 = archive.header.read_one(
      prefix + "/osm_node_ids/number_of_elements.meta",
    )
    archive.copy_vector(index, prefix + "/osm_node_ids/packed", 8UL)
  })
  let tree_blocks : ArrayView[(String, UInt64)] = [
    ("/search_tree", 16UL),
    ("/search_tree_level_starts", 8UL),
  ]
  check_leaf_file(leaf)
  self.copy_archive_vectors(
    index, ".osrm.ramIndex", "/common/rtree", tree_blocks,
  )
  if storage_path_exists(self.config.get_path(".osrm.openareas")) {
    self.copy_archive_vectors(index, ".osrm.openareas", "/common/open_areas", [
      ("/areas", storage_record_width((None : @model.AreaPolygonSegment?))),
      ("/bbox_corners", 8UL),
      ("/vertices", 8UL),
      ("/ring_lengths", 4UL),
    ])
    ignore(index.get_block_ptr(AREA_RTREE_FILE_INDEX))
    check_leaf_file(area_leaf)
    self.copy_archive_vectors(
      index, ".osrm.openareas.ramIndex", "/common/open_areas/rtree", tree_blocks,
    )
  }
  StorageArchive::read(self.config.get_path(".osrm.properties"), archive => {
    let name = "/common/properties"
    ignore(@model.read_profile_properties(archive.header, name))
    archive.copy_block(
      index,
      name,
      storage_record_width((None : @model.ProfileProperties?)),
    )
  })
  if storage_path_exists(self.config.get_path(".osrm.partition")) {
    StorageArchive::read(self.config.get_path(".osrm.partition"), archive => {
      let prefix = "/mld/multilevelpartition"
      archive.copy_block(index, prefix + "/level_data", 272UL)
      archive.copy_vectors(index, prefix, [
        ("/partition", 8UL),
        ("/cell_to_children", 4UL),
      ])
    })
  }
  if storage_path_exists(self.config.get_path(".osrm.cells")) {
    self.copy_archive_vectors(index, ".osrm.cells", "/mld/cellstorage", [
      ("/source_boundary", 4UL),
      ("/destination_boundary", 4UL),
      ("/cells", storage_record_width((None : @mld_data.CellData?))),
      ("/level_to_cell_offset", 8UL),
    ])
  }
  self.copy_archive_vectors(
    index,
    ".osrm.maneuver_overrides",
    "/common/maneuver_overrides",
    [
      (
        "/overrides",
        storage_record_width((None : @model.StorageManeuverOverride?)),
      ),
      ("/node_sequences", 4UL),
    ],
  )
}

///|
fn Storage::check_connectivity(
  self : Storage,
  index : @io.SharedDataIndex,
  checksum : UInt32,
  graph_path : String,
) -> Unit raise {
  if self.config.is_required_configured_input("osrm.edges") {
    let address = view_block_address(
      index, "/common/connectivity_checksum", 1, 4,
    )
    let bytes = Bytes::make(4, 0)
    @sys.shm_read(address, 0, bytes, bytes.length())
    let turns = bytes.unsafe_read_uint32_le(0)
    if turns != checksum {
      let edges_path = self.config.get_path(".osrm.edges")
      raise @base.exception(
        "Connectivity checksum \{checksum} in \{graph_path} does not equal to checksum \{turns} in \{edges_path}",
      )
    }
  }
}

///|
pub fn Storage::populate_updatable_data(
  self : Storage,
  index : @io.SharedDataIndex,
) -> Unit raise {
  StorageArchive::read(self.config.get_path(".osrm.geometry"), archive => {
    let prefix = "/common/segment_data"
    archive.copy_vectors(index, prefix, [("/index", 4UL), ("/nodes", 4UL)])
    for
      field in [
        "/forward_weights", "/reverse_weights", "/forward_durations", "/reverse_durations",
      ] {
      let _ : UInt64 = archive.header.read_one(
        prefix + field + "/number_of_elements.meta",
      )
      archive.copy_vector(index, prefix + field + "/packed", 8UL)
    }
    archive.copy_vectors(index, prefix, [
      ("/forward_data_sources", 1UL),
      ("/reverse_data_sources", 1UL),
    ])
  })
  StorageArchive::read(self.config.get_path(".osrm.datasource_names"), archive => {
    let name = "/common/data_sources_names"
    ignore(@model.read_datasources(archive.header, name))
    archive.copy_block(
      index,
      name,
      storage_record_width((None : @model.Datasources?)),
    )
  })
  self.copy_archive_vectors(
    index,
    ".osrm.turn_weight_penalties",
    "/common/turn_penalty",
    [("/weight", 2UL)],
  )
  self.copy_archive_vectors(
    index,
    ".osrm.turn_duration_penalties",
    "/common/turn_penalty",
    [("/duration", 2UL)],
  )
  let properties = @model.read_profile_properties_file(
    self.config.get_path(".osrm.properties"),
  )
  let metric = properties.get_weight_name()

  let ch_path = self.config.get_path(".osrm.hsgr")
  if storage_path_exists(ch_path) {
    StorageArchive::read(ch_path, archive => {
      let checksum : UInt32 = archive.header.read_one(
        "/ch/connectivity_checksum",
      )
      let prefix = "/ch/metrics/" + metric
      archive.copy_vectors(index, prefix + "/contracted_graph", [
        ("/node_array", 4UL),
        ("/edge_array", 20UL),
      ])
      let exclude = prefix + "/exclude"
      let count = archive.header.read_element_count64(exclude)
      for i in 0UL..<count {
        archive.copy_flags(index, exclude + "/\{i}/edge_filter")
      }
      self.check_connectivity(index, checksum, ch_path)
    })
  }
  let cells_path = self.config.get_path(".osrm.cell_metrics")
  if storage_path_exists(cells_path) {
    StorageArchive::read(cells_path, archive => {
      let exclude = "/mld/metrics/" + metric + "/exclude"
      let count = archive.header.read_element_count64(exclude)
      for i in 0UL..<count {
        archive.copy_vectors(index, exclude + "/\{i}", [
          ("/weights", 4UL),
          ("/durations", 4UL),
          ("/distances", 4UL),
        ])
      }
    })
  }
  let mld_path = self.config.get_path(".osrm.mldgr")
  if storage_path_exists(mld_path) {
    StorageArchive::read(mld_path, archive => {
      let checksum : UInt32 = archive.header.read_one(
        "/mld/connectivity_checksum",
      )
      let prefix = "/mld/multilevelgraph"
      archive.copy_vectors(index, prefix, [
        ("/node_array", 4UL),
        ("/edge_array", 8UL),
        ("/node_to_edge_offset", 1UL),
        ("/node_weights", 4UL),
        ("/node_durations", 4UL),
        ("/node_distances", 4UL),
      ])
      archive.copy_flags(index, prefix + "/is_forward_edge")
      archive.copy_flags(index, prefix + "/is_backward_edge")
      self.check_connectivity(index, checksum, mld_path)
    })
  }
}

///|
// A region record contains a 255-byte name, an 8-byte timestamp and a
// 2-byte project ID. The timestamp and the record stride are 8-byte aligned.
const STORAGE_REGION_STRIDE = 272

///|
const STORAGE_REGION_KEY_OFFSET : Int32 = @io.MAX_SHARED_REGIONS *
  STORAGE_REGION_STRIDE

///|
priv struct StorageRegister {
  regions : @io.SharedRegionRegister
  reserved : FixedArray[Bool]
}

///|
fn StorageRegister::new() -> StorageRegister {
  {
    regions: @io.SharedRegionRegister::new(),
    reserved: FixedArray::make(@io.MAX_SHM_KEYS, false),
  }
}

///|
impl SharedMonitorData for StorageRegister with fn name() {
  @io.SharedRegionRegister::name()
}

///|
impl SharedMonitorData for StorageRegister with fn size() {
  STORAGE_REGION_KEY_OFFSET + @io.MAX_SHM_KEYS
}

///|
impl SharedMonitorData for StorageRegister with fn alignment() {
  8
}

///|
impl SharedMonitorData for StorageRegister with fn from_bytes(bytes) {
  let result = StorageRegister::new()
  for slot in 0..<@io.MAX_SHARED_REGIONS {
    let offset = slot * STORAGE_REGION_STRIDE
    let region = result.regions.get_region(slot.to_uint16())
    for i in 0..<region.name.length() {
      region.name[i] = bytes[offset + i]
    }
    region.timestamp = bytes.unsafe_read_uint64_le(offset + 256)
    region.proj_id = @io.Bytewise::from_bytes(bytes[offset + 264:offset + 266]) catch {
      _ => 0
    }
  }
  // Reserve the fixed set in order, then free the holes in the shared bitmap.
  for _ in 0..<@io.MAX_SHM_KEYS {
    ignore(result.regions.reserve_key()) catch {
      _ => ()
    }
  }
  for i in 0..<@io.MAX_SHM_KEYS {
    let in_use = bytes[STORAGE_REGION_KEY_OFFSET + i] != 0
    result.reserved[i] = in_use
    if !in_use {
      result.regions.release_key(i.to_uint16())
    }
  }
  result
}

///|
impl SharedMonitorData for StorageRegister with fn to_bytes(self) {
  let bytes = FixedArray::make(
    STORAGE_REGION_KEY_OFFSET + @io.MAX_SHM_KEYS,
    b'\x00',
  )
  for slot in 0..<@io.MAX_SHARED_REGIONS {
    let offset = slot * STORAGE_REGION_STRIDE
    let region = self.regions.get_region(slot.to_uint16())
    for i, byte in region.name {
      bytes[offset + i] = byte
    }
    bytes.unsafe_write_uint64_le(offset + 256, region.timestamp)
    let project = @io.Bytewise::to_bytes(region.proj_id)
    bytes[offset + 264] = project[0]
    bytes[offset + 265] = project[1]
  }
  for i, reserved in self.reserved {
    if reserved {
      bytes[STORAGE_REGION_KEY_OFFSET + i] = b'\x01'
    }
  }
  Bytes::from_array(bytes[:])
}

///|
priv struct PendingStorageRegion {
  name : String
  memory : SharedMemory
  project : ProjID
  region : @io.AllocatedRegion
}

///|
fn write_storage_region_key(
  view : SharedDataView,
  project : ProjID,
  in_use : Bool,
) -> Unit raise {
  // Only the datastore writes the key bitmap, under its file lock.
  let offset = view.offset + STORAGE_REGION_KEY_OFFSET + project.to_int()
  let value = if in_use { b"\x01" } else { b"\x00" }
  @sys.shm_write(view.mapping.address(), offset, value, 1)
}

///|
fn setup_storage_region(
  view : SharedDataView,
  register : StorageRegister,
  name : String,
  layout : &@io.BaseDataLayout,
) -> PendingStorageRegion raise {
  let project = register.regions.reserve_key()
  // A reservation survives a publication timeout. Write it before allocating
  // the segment, independently of the records published under the region lock.
  write_storage_region_key(view, project, true)
  register.reserved[project.to_int()] = true
  if region_exists(project) {
    @base.Log::new(@base.LogWarning)
    .write("Old shared memory region \{project} still exists.")
    .flush()
    @base.UnbufferedLog::new(@base.LogInfo)
    .write("Retrying removal of shared memory region \{project}")
    .flush()
    ignore(remove(project))
    wait_for_detach(project, 5000)
    @base.UnbufferedLog::new(@base.LogInfo).write("ok.").flush()
  }
  let writer = @io.BufferWriter::new()
  @io.write(writer, layout)
  let encoded = writer.get_buffer()
  let size = layout.get_size_of_layout()
  let header_size = encoded.length().to_uint64()
  guard size <= 0x7fffffffffffffffUL - header_size else {
    raise @base.exception("Shared memory layout is too large")
  }
  let region_size = size + header_size
  @base.Log::new(@base.LogInfo)
  .write("Data layout has a size of \{encoded.length()} bytes")
  .flush()
  @base.Log::new(@base.LogInfo)
  .write("Allocating shared memory of \{region_size} bytes")
  .flush()
  let memory = make_shared_memory(project, size=region_size)
  errdefer {
    ignore(remove(project)) catch {
      _ => ()
    }
    memory.close() catch {
      _ => ()
    }
  }
  @sys.shm_write(memory.ptr(), 0, encoded, encoded.length())
  let region : @io.AllocatedRegion = {
    memory_ptr: (memory.ptr() + encoded.length().to_int64()).reinterpret_as_uint64(),
    layout,
  }
  { name, memory, project, region, }
}

///|
fn read_storage_region(memory : SharedMemory) -> @io.AllocatedRegion raise {
  let limit = memory.size().min(2147483647UL)
  for size = 4096UL.min(limit) {
    let bytes = Bytes::make(size.to_int(), 0)
    @sys.shm_read(memory.ptr(), 0, bytes, bytes.length())
    let reader = @io.BufferReader::new(bytes)
    let layout = @io.ContiguousDataLayout::new()
    @io.read(reader, layout) catch {
      @base.RuntimeError::RuntimeError(@base.UnexpectedEndOfFile, _) if size <
        limit => continue (size * 2UL).min(limit)
      error => raise error
    }
    let header_size = reader.get_position().to_uint64()
    if layout.get_size_of_layout() > memory.size() - header_size {
      raise @base.exception("Invalid shared memory layout size")
    }
    break {
      memory_ptr: memory.ptr().reinterpret_as_uint64() + header_size,
      layout,
    }
  }
}

///|
fn acquire_storage_region_mutex(
  lock : MutexType,
  max_wait : Int32,
) -> Bool raise {
  if max_wait < 0 {
    lock.lock()
    return true
  }
  let start = @bench.monotonic_clock_start()
  let deadline = max_wait.to_double() * 1000000.0
  while !@sys.shm_mutex_trylock(lock.mapping.address()) {
    if @bench.monotonic_clock_end(start) >= deadline {
      @base.Log::new(@base.LogError)
      .write(
        "Could not acquire current region lock after \{max_wait} seconds. Data update failed.",
      )
      .flush()
      return false
    }
    @sys.sleep_millis(10)
  }
  true
}

///|
fn publish_storage_regions(
  monitor : SharedMonitor[StorageRegister],
  register : StorageRegister,
  pending : Array[PendingStorageRegion],
  retired : Array[(ProjID, SharedMemory)],
  max_wait : Int32,
) -> Bool raise {
  let lock = monitor.get_mutex()
  if !acquire_storage_region_mutex(lock, max_wait) {
    return false
  }
  defer (lock.unlock() catch { _ => () })
  for handle in pending {
    let id = register.regions.find(handle.name)
    if id == @io.INVALID_REGION_ID {
      ignore(register.regions.register(handle.name, handle.project))
    } else {
      let previous = register.regions.get_region(id)
      guard previous.proj_id.to_int() < @io.MAX_SHM_KEYS else {
        raise @base.exception("Invalid shared memory project ID")
      }
      retired.push((previous.proj_id, make_shared_memory(previous.proj_id)))
      previous.proj_id = handle.project
      previous.timestamp += 1UL
    }
  }
  monitor.write_data(register)
  true
}

///|
fn retire_storage_regions(
  monitor : SharedMonitor[StorageRegister],
  retired : Array[(ProjID, SharedMemory)],
) -> Unit raise {
  let view = monitor.data()
  for item in retired {
    let (project, _) = item
    @base.UnbufferedLog::new(@base.LogInfo)
    .write("Marking old shared memory region \{project} for removal... ")
    .flush()
    if remove(project) {
      @base.UnbufferedLog::new(@base.LogInfo)
      .write("waiting for clients to detach...")
      .flush()
      wait_for_detach(project, 5000)
      @base.UnbufferedLog::new(@base.LogInfo).write("ok.").flush()
    } else {
      @base.UnbufferedLog::new(@base.LogInfo).write("failed.").flush()
    }
    write_storage_region_key(view, project, false)
  }
  @base.Log::new(@base.LogInfo).write("All clients switched.").flush()
}

///|
pub fn Storage::run(
  self : Storage,
  max_wait : Int32,
  dataset_name : String,
  only_metric : Bool,
) -> Int32 raise {
  // Debug builds assert that the storage configuration is valid.
  @base.get_instance().unmute()
  let lock_path = get_lock_dir() + "/osrm-datastore.lock"
  if !storage_path_exists(lock_path) {
    ensure_lock_file(lock_path)
  }
  let file_lock = @sys.FileLock::open(lock_path)
  defer (file_lock.close() catch { _ => () })
  if !file_lock.try_lock() {
    @base.UnbufferedLog::new(@base.LogWarning)
    .write("Data update in progress, waiting until it finishes... ")
    .flush()
    file_lock.lock()
    @base.UnbufferedLog::new(@base.LogWarning).write("ok.").flush()
  }
  // Match scoped_lock by releasing before closing the file descriptor.
  defer (file_lock.unlock() catch { _ => () })

  if @sys.fileio_platform() == @sys.FileIOPlatform::Linux {
    @sys.mlockall_current_future() catch {
      _ =>
        @base.Log::new(@base.LogWarning)
        .write("Could not request RAM lock")
        .flush()
    }
  }

  let monitor = SharedMonitor::new(StorageRegister::new())
  defer (monitor.close() catch { _ => () })
  let view = monitor.data()
  let register = monitor.read_data()
  let pending : Array[PendingStorageRegion] = []
  let retired : Array[(ProjID, SharedMemory)] = []
  let mut published = false
  defer {
    for handle in pending {
      if !published {
        ignore(remove(handle.project)) catch {
          _ => ()
        }
      }
      handle.memory.close() catch {
        _ => ()
      }
    }
    for item in retired {
      let (_, memory) = item
      memory.close() catch {
        _ => ()
      }
    }
  }
  let static_name = dataset_name + "/static"
  let mut read_only_memory : SharedMemory? = None
  defer (if read_only_memory is Some(memory) {
    memory.close() catch {
      _ => ()
    }
  })
  let static_region = if only_metric {
    let id = register.regions.find(static_name)
    guard id != @io.INVALID_REGION_ID else {
      raise @base.exception(
        "Cannot update the metric to a dataset that does not exist yet.",
      )
    }
    let memory = make_shared_memory(register.regions.get_region(id).proj_id)
    read_only_memory = Some(memory)
    read_storage_region(memory)
  } else {
    let layout = @io.ContiguousDataLayout::new()
    ignore(self.populate_layout_with_rtree(layout))
    ignore(self.populate_layout_with_open_area_rtree(layout))
    self.populate_layout(layout, self.get_static_files()[:])
    let handle = setup_storage_region(view, register, static_name, layout)
    pending.push(handle)
    handle.region
  }
  let layout = @io.ContiguousDataLayout::new()
  self.populate_layout(layout, self.get_updatable_files()[:])
  let updatable = setup_storage_region(
    view,
    register,
    dataset_name + "/updatable",
    layout,
  )
  pending.push(updatable)
  let index = @io.SharedDataIndex::new([static_region, updatable.region])
  if !only_metric {
    self.populate_static_data(index)
  }
  self.populate_updatable_data(index)
  published = publish_storage_regions(
    monitor, register, pending, retired, max_wait,
  )
  if published {
    @base.Log::new(@base.LogInfo)
    .write("All data loaded. Notify all clients about new data in:")
    .flush()
    for handle in pending {
      @base.Log::new(@base.LogInfo)
      .write("\{handle.name}\t\{handle.project}")
      .flush()
    }
    monitor.notify_all()
    retire_storage_regions(monitor, retired)
  }
  0
}
