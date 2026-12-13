// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/datafacade/mmap_memory_allocator.cpp, src/engine/datafacade/process_memory_allocator.cpp

///|
priv struct PortableMemoryBlock {
  data : FixedArray[Byte]
  read_only : Bool
}

///|
let portable_memory_blocks : @sorted_map.SortedMap[Int64, PortableMemoryBlock] = @sorted_map.SortedMap([],
)

///|
let next_portable_memory_address : Ref[Int64] = Ref(8L)

///|
fn allocate_portable_memory(
  size : Int32,
  read_only~ : Bool,
) -> (Int64, FixedArray[Byte]) raise {
  let address = next_portable_memory_address.val
  // Round up to eight bytes and reserve an extra eight-byte gap. Never reuse
  // addresses, so an address into a freed block cannot alias a new block.
  let stride = ((size.to_int64() + 7L) / 8L + 1L) * 8L
  guard address <= 9223372036854775807L - stride else {
    raise @base.exception(
      "Allocating \{size} bytes failed: address space exhausted",
    )
  }
  let data = FixedArray::make(size, b'\x00')
  portable_memory_blocks[address] = { data, read_only, }
  next_portable_memory_address.val = address + stride
  (address, data)
}

///|
fn mmap_file_readonly_impl(path : String) -> (Int64, Int64) raise {
  let file = match vfs_files.get(path) {
    Some(file) => file
    None => {
      let errno = if vfs_parent_is_file(path) {
        20
      } else if vfs_is_directory(path) {
        19
      } else {
        2
      }
      raise @base.exception("File \{path} mapping failed: errno \{errno}")
    }
  }
  let contents = file.data
  let size = contents.length()
  if size == 0 {
    return (0L, 0L)
  }
  let (address, data) = allocate_portable_memory(size, read_only=true)
  data.blit_from_bytes(0, contents, 0, size)
  (address, size.to_int64())
}

///|
fn munmap_file_impl(address : Int64, length : Int64) -> Unit raise {
  if length == 0L {
    return
  }
  guard portable_memory_blocks.get(address) is Some(block) &&
    block.read_only &&
    block.data.length().to_int64() == length else {
    raise @base.exception("Unmapping \{length} bytes failed: errno 22")
  }
  portable_memory_blocks.remove(address)
}

///|
fn mem_alloc_zeroed_impl(size : Int64) -> Int64 raise {
  guard size >= 0L else {
    raise @base.exception("Allocating \{size} bytes failed: size is negative")
  }
  guard size <= 2147483647L else {
    raise @base.exception(
      "Allocating \{size} bytes failed: size exceeds Int array length",
    )
  }
  let (address, _) = allocate_portable_memory(size.to_int(), read_only=false)
  address
}

///|
/// Releases the address returned by `mem_alloc_zeroed`. Zero is a no-op.
pub fn mem_free(address : Int64) -> Unit raise {
  if address == 0L {
    return
  }
  guard portable_memory_blocks.get(address) is Some(block) && !block.read_only else {
    raise @base.exception(
      "Freeing memory at \{address} failed: invalid allocation address",
    )
  }
  portable_memory_blocks.remove(address)
}
