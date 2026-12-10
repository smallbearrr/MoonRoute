// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/shared_datatype.hpp

///|
pub const MAX_NAME_LENGTH : Int32 = 254

///|
pub const MAX_SHARED_REGIONS : Int32 = 512

///|
pub const MAX_SHM_KEYS : Int32 = MAX_SHARED_REGIONS * 2

///|
pub const INVALID_REGION_ID : UInt16 = 65535

///|
pub type ProjID = UInt16

///|
pub type RegionID = UInt16

///|
/// Block names use lexicographic UTF-8 byte ordering.
#derive(Eq)
pub(all) struct DataLayoutName(String)

///|
pub impl Compare for DataLayoutName with fn compare(self, other) {
  @utf8.encode(self.0).lexical_compare(@utf8.encode(other.0))
}

///|
/// The block map is shared by the concrete layouts and is available to derived layouts.
pub(open) trait BaseDataLayout {
  fn blocks(Self) -> @sorted_map.SortedMap[DataLayoutName, Block]
  fn set_block(Self, String, Block) -> Unit = _
  fn get_block(Self, String) -> Block raise = _
  fn get_block_entries(Self, String) -> UInt64 raise = _
  fn get_block_size(Self, String) -> UInt64 raise = _
  fn has_block(Self, String) -> Bool = _
  fn list(Self, String) -> Array[String] = _
  fn get_block_ptr(Self, UInt64, String) -> UInt64 raise
  fn get_size_of_layout(Self) -> UInt64
}

///|
impl BaseDataLayout with fn set_block(self, name, block) {
  self.blocks()[DataLayoutName(name)] = block
}

///|
impl BaseDataLayout with fn get_block(self, name) {
  match self.blocks().get(DataLayoutName(name)) {
    Some(block) => block
    None => raise @base.exception("Could not find block " + name)
  }
}

///|
impl BaseDataLayout with fn get_block_entries(self, name) {
  self.get_block(name).num_entries
}

///|
impl BaseDataLayout with fn get_block_size(self, name) {
  self.get_block(name).byte_size
}

///|
impl BaseDataLayout with fn has_block(self, name) {
  self.blocks().contains(DataLayoutName(name))
}

///|
impl BaseDataLayout with fn list(self, name_prefix) {
  let returned : Map[String, Bool] = Map([])
  let result = []
  for key, _ in self.blocks().iter2() {
    let name = key.0
    if name.has_prefix(name_prefix) {
      let trimmed_name = trim_name(name_prefix, name)
      if !returned.contains(trimmed_name) {
        returned[trimmed_name] = true
        result.push(trimmed_name)
      }
    }
  }
  result
}

///|
fn trim_name(name_prefix : String, name : String) -> String {
  if name_prefix.has_suffix("/") {
    for position = name_prefix.length()
        position < name.length()
        position = position + 1 {
      if name[position] == '/' {
        return name[0:position].to_owned()
      }
    }
  }
  name
}

///|
pub struct ContiguousDataLayout {
  blocks : @sorted_map.SortedMap[DataLayoutName, Block]
}

///|
pub fn ContiguousDataLayout::new() -> ContiguousDataLayout {
  { blocks: @sorted_map.SortedMap([]), }
}

///|
pub impl BaseDataLayout for ContiguousDataLayout with fn blocks(self) {
  self.blocks
}

///|
pub impl BaseDataLayout for ContiguousDataLayout with fn get_size_of_layout(
  self,
) {
  let mut result = 0UL
  for _, block in self.blocks.iter2() {
    result = result + block.byte_size + 64UL
  }
  result
}

///|
/// Addresses are byte offsets from the caller's buffer origin.
pub impl BaseDataLayout for ContiguousDataLayout with fn get_block_ptr(
  self,
  base_address,
  name,
) {
  let _ = BaseDataLayout::get_block(self, name)
  let mut address = base_address
  for block_name, block in self.blocks.iter2() {
    address = (address - 1UL + 64UL) & 0xFFFFFFFFFFFFFFC0UL
    if block_name.0 == name {
      return address
    }
    address = address + block.byte_size
  }
  raise @base.exception("Could not find block " + name)
}

///|
pub extend ContiguousDataLayout with BaseDataLayout::{
  blocks,
  set_block,
  get_block,
  get_block_entries,
  get_block_size,
  has_block,
  list,
  get_block_ptr,
  get_size_of_layout,
}

///|
pub struct TarDataLayout {
  blocks : @sorted_map.SortedMap[DataLayoutName, Block]
}

///|
pub fn TarDataLayout::new() -> TarDataLayout {
  { blocks: @sorted_map.SortedMap([]), }
}

///|
pub impl BaseDataLayout for TarDataLayout with fn blocks(self) {
  self.blocks
}

///|
pub impl BaseDataLayout for TarDataLayout with fn get_size_of_layout(self) {
  let mut result = 0UL
  for _, block in self.blocks.iter2() {
    result = result + block.byte_size
  }
  result
}

///|
pub impl BaseDataLayout for TarDataLayout with fn get_block_ptr(
  self,
  base_address,
  name,
) {
  base_address + BaseDataLayout::get_block(self, name).offset
}

///|
pub extend TarDataLayout with BaseDataLayout::{
  blocks,
  set_block,
  get_block,
  get_block_entries,
  get_block_size,
  has_block,
  list,
  get_block_ptr,
  get_size_of_layout,
}

///|
pub(all) struct SharedRegion {
  name : FixedArray[Byte]
  mut timestamp : UInt64
  mut proj_id : ProjID
}

///|
pub fn SharedRegion::new(
  name : String,
  timestamp : UInt64,
  proj_id : ProjID,
) -> SharedRegion {
  let stored = FixedArray::make(MAX_NAME_LENGTH + 1, b'\x00')
  write_region_name(stored, name)
  { name: stored, timestamp, proj_id, }
}

///|
fn write_region_name(stored : FixedArray[Byte], name : String) -> Unit {
  let bytes = @utf8.encode(name)
  let length = bytes.length().min(MAX_NAME_LENGTH)
  for index in 0..<length {
    stored[index] = bytes[index]
  }
  for index in length..<stored.length() {
    stored[index] = b'\x00'
  }
}

///|
pub fn SharedRegion::default() -> SharedRegion {
  {
    name: FixedArray::make(MAX_NAME_LENGTH + 1, b'\x00'),
    timestamp: 0UL,
    proj_id: 0,
  }
}

///|
pub fn SharedRegion::is_empty(self : SharedRegion) -> Bool {
  self.timestamp == 0UL
}

///|
pub struct SharedRegionRegister {
  regions : FixedArray[SharedRegion]
  shm_key_in_use : FixedArray[Bool]
}

///|
pub fn SharedRegionRegister::new() -> SharedRegionRegister {
  {
    regions: FixedArray::makei(MAX_SHARED_REGIONS, _ => SharedRegion::default()),
    shm_key_in_use: FixedArray::make(MAX_SHM_KEYS, false),
  }
}

///|
pub fn SharedRegionRegister::find(
  self : SharedRegionRegister,
  name : String,
) -> RegionID {
  self.find_bytes(@utf8.encode(name))
}

///|
/// Finds a region by its raw name bytes, including names returned by `list`.
pub fn SharedRegionRegister::find_bytes(
  self : SharedRegionRegister,
  name : Bytes,
) -> RegionID {
  for index, region in self.regions {
    if same_region_name(region.name, name) {
      return index.to_uint16()
    }
  }
  INVALID_REGION_ID
}

///|
fn same_region_name(stored : FixedArray[Byte], name : Bytes) -> Bool {
  for index in 0..<MAX_NAME_LENGTH {
    let expected = if index < name.length() { name[index] } else { b'\x00' }
    if stored[index] != expected {
      return false
    }
    if expected == b'\x00' {
      return true
    }
  }
  true
}

///|
pub fn SharedRegionRegister::register(
  self : SharedRegionRegister,
  name : String,
  proj_id : ProjID,
) -> RegionID raise {
  for index, region in self.regions {
    if region.is_empty() {
      write_region_name(region.name, name)
      region.timestamp = 1UL
      region.proj_id = proj_id
      return index.to_uint16()
    }
  }
  raise @base.exception(
    "No shared memory regions left. Could not register " + name + ".",
  )
}

///|
/// Names end at the first zero byte and can contain an incomplete UTF-8 suffix.
pub fn SharedRegionRegister::list(self : SharedRegionRegister) -> Array[Bytes] {
  let result = []
  for region in self.regions {
    if !region.is_empty() {
      let end = for index in 0..<region.name.length() {
        if region.name[index] == b'\x00' {
          break index
        }
      } nobreak {
        region.name.length()
      }
      result.push(Bytes::from_array(region.name[0:end]))
    }
  }
  result
}

///|
pub fn SharedRegionRegister::get_region(
  self : SharedRegionRegister,
  key : RegionID,
) -> SharedRegion {
  self.regions[key.to_int()]
}

///|
pub fn SharedRegionRegister::reserve_key(
  self : SharedRegionRegister,
) -> ProjID raise {
  for index, in_use in self.shm_key_in_use {
    if !in_use {
      self.shm_key_in_use[index] = true
      return index.to_uint16()
    }
  }
  raise @base.exception("Could not reserve a new SHM key. All keys are in use")
}

///|
pub fn SharedRegionRegister::release_key(
  self : SharedRegionRegister,
  proj_id : ProjID,
) -> Unit {
  self.shm_key_in_use[proj_id.to_int()] = false
}

///|
pub fn SharedRegionRegister::name() -> String {
  "osrm-region"
}

///|
pub fn write(writer : BufferWriter, layout : &BaseDataLayout) -> Unit {
  let blocks = layout.blocks()
  writer.write_element_count64(blocks.length().to_uint64())
  for name, block in blocks.iter2() {
    let bytes = @utf8.encode(name.0)
    writer.write_element_count64(bytes.length().to_uint64())
    writer.write_from(bytes.to_array())
    writer.write_from(block.num_entries)
    writer.write_from(block.byte_size)
    writer.write_from(block.offset)
  }
}

///|
pub fn read(reader : BufferReader, layout : &BaseDataLayout) -> Unit raise {
  let count = reader.read_element_count64()
  for index = 0UL; index < count; index = index + 1UL {
    let length = reader.read_element_count64()
    if length > 2147483647UL {
      raise @base.exception("layout block name exceeds buffer capacity")
    }
    let bytes : Array[Byte] = reader.read_into(width=length.to_int())
    let name = @utf8.decode(Bytes::from_array(bytes[:])) catch {
      _ => raise @base.exception("invalid block name encoding")
    }
    let block = Block::new(
      reader.read_into(),
      reader.read_into(),
      reader.read_into(),
    )
    // Reading inserts new entries and preserves entries already present.
    if !layout.has_block(name) {
      layout.set_block(name, block)
    }
  }
}
