// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/mmap_memory_allocator.hpp, src/engine/datafacade/mmap_memory_allocator.cpp

///|
/// Owns the archive mappings and R-tree paths backing the index. Call `close`
/// after the index and its block addresses are no longer needed.
pub struct MMapMemoryAllocator {
  priv index : @io.SharedDataIndex
  priv facade_cache : FacadeDataCache
  priv mapped_files : Array[(Int64, Int64)]
  priv leaf_paths : Array[Int64]
}

///|
pub fn MMapMemoryAllocator::new(
  config : @storage.StorageConfig,
) -> MMapMemoryAllocator raise {
  let storage = @storage.Storage::new(config)
  let regions : Array[@io.AllocatedRegion] = []
  let mapped_files : Array[(Int64, Int64)] = []
  let leaf_paths : Array[Int64] = []
  errdefer (release_mmap_regions(mapped_files, leaf_paths) catch { _ => () })

  fn add_leaf_path(path : String, layout : @io.TarDataLayout) raise {
    let size = layout.get_size_of_layout()
    guard size <= 2147483647UL else {
      raise @base.exception("R-tree path is too large: \{path}")
    }
    // Storage sizes this zero-offset block in UTF-8 bytes, including the NUL.
    let buffer = FixedArray::make(size.to_int(), b'\x00')
    let mut offset = 0
    for character in path {
      offset += buffer.set_utf8_char(offset, character)
    }
    let bytes = Bytes::from_array(buffer)
    let address = @sys.mem_alloc_zeroed(size.reinterpret_as_int64())
    leaf_paths.push(address)
    @sys.shm_write(address, 0, bytes, bytes.length())
    regions.push({ memory_ptr: address.reinterpret_as_uint64(), layout, })
  }

  let rtree_layout = @io.TarDataLayout::new()
  add_leaf_path(storage.populate_layout_with_rtree(rtree_layout), rtree_layout)

  // Each path has its own zero-offset block and therefore its own region.
  let open_area_layout = @io.TarDataLayout::new()
  let open_area_path = storage.populate_layout_with_open_area_rtree(
    open_area_layout,
  )
  if !open_area_path.is_empty() {
    add_leaf_path(open_area_path, open_area_layout)
  }

  let static_files = storage.get_static_files()
  let updatable_files = storage.get_updatable_files()
  for files in [static_files, updatable_files] {
    for file in files {
      let (_, path) = file
      match @sys.fs_path_status(path) {
        -2 | -20 => continue
        0 => ()
        status =>
          raise @base.exception(
            "Cannot check path '\{path}' (errno \{(-status)})",
          )
      }
      let (address, length) = @sys.mmap_file_readonly(path)
      guard length > 0L else {
        raise @base.exception("File \{path} mapping failed: empty file")
      }
      mapped_files.push((address, length))
      let layout = @io.TarDataLayout::new()
      @storage.populate_layout_from_file(path, layout)
      regions.push({ memory_ptr: address.reinterpret_as_uint64(), layout, })
    }
  }

  {
    index: @io.SharedDataIndex::new(regions),
    facade_cache: FacadeDataCache::new(),
    mapped_files,
    leaf_paths,
  }
}

///|
pub impl ContiguousBlockAllocator for MMapMemoryAllocator with fn get_index(
  self,
) {
  self.index
}

///|
pub extend MMapMemoryAllocator with ContiguousBlockAllocator::{get_index}

///|
pub impl ContiguousBlockAllocator for MMapMemoryAllocator with fn get_facade_cache(
  self,
) {
  Some(self.facade_cache)
}

///|
/// Releases the paths and mappings after the index and its block addresses
/// are no longer needed. Repeated calls are safe and retry failed unmaps.
pub fn MMapMemoryAllocator::close(self : MMapMemoryAllocator) -> Unit raise {
  self.facade_cache.clear()
  release_mmap_regions(self.mapped_files, self.leaf_paths)
}

///|
fn release_mmap_regions(
  mapped_files : Array[(Int64, Int64)],
  leaf_paths : Array[Int64],
) -> Unit raise {
  for address in leaf_paths {
    @sys.mem_free(address)
  }
  leaf_paths.clear()
  let mut first_error : Error? = None
  mapped_files.retain(mapping => {
    let (address, length) = mapping
    try {
      @sys.munmap_file(address, length)
      false
    } catch {
      error => {
        if first_error is None {
          first_error = Some(error)
        }
        true
      }
    }
  })
  if first_error is Some(error) {
    raise error
  }
}
