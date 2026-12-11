// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade_factory.hpp

///|
/// `Facade` is the concrete facade type for the selected algorithm.
pub struct DataFacadeFactory[Facade] {
  priv facades : Array[Facade?]
  priv name_to_class : Map[String, @model.ClassData]
  priv properties : @model.ProfileProperties?
}

///|
pub fn[Facade] DataFacadeFactory::default() -> DataFacadeFactory[Facade] {
  { facades: [], name_to_class: Map([]), properties: None, }
}

///|
/// Builds the facades for the selected routing algorithm.
pub fn[Allocator : @engine_datafacade.ContiguousBlockAllocator, Facade] DataFacadeFactory::new(
  allocator : Allocator,
  build_facade : (Allocator, String, Int32) -> Facade raise,
  algorithm~ : @engine_types.Algorithm,
) -> DataFacadeFactory[Facade] raise {
  if !@engine_types.has_exclude_flags(algorithm) {
    return DataFacadeFactory::new_without_exclude_flags(allocator, build_facade)
  }
  let index = allocator.get_index()
  let properties : @model.ProfileProperties = read_profile_properties(index)
  let metric_name = properties.get_weight_name()
  let identifier = @engine_types.identifier(algorithm)
  let prefixes = index.list("/\{identifier}/metrics/\{metric_name}/exclude/")
  if prefixes.is_empty() {
    let name = @engine_types.name(algorithm)
    raise @base.exception(
      "Could not find any metrics for \{name} in the data. Did you load the right dataset?",
    )
  }
  let facades = Array::make(prefixes.length(), None)
  for prefix in prefixes {
    let slot = exclude_index(prefix)
    facades[slot] = Some(build_facade(allocator, metric_name, slot))
  }
  let name_to_class = Map([])
  for class_index, name in properties.class_names {
    if !name.is_empty() {
      name_to_class[name] = @model.getClassData(class_index)
    }
  }
  { facades, name_to_class, properties: Some(properties), }
}

///|
/// Builds the default facade for an algorithm without exclude flag support.
pub fn[Allocator : @engine_datafacade.ContiguousBlockAllocator, Facade] DataFacadeFactory::new_without_exclude_flags(
  allocator : Allocator,
  build_facade : (Allocator, String, Int32) -> Facade raise,
) -> DataFacadeFactory[Facade] raise {
  let properties : @model.ProfileProperties = read_profile_properties(
    allocator.get_index(),
  )
  let facade = build_facade(allocator, properties.get_weight_name(), 0)
  { facades: [Some(facade)], name_to_class: Map([]), properties: None, }
}

///|
/// Selects the facade for a base request, including its requested exclusions.
pub fn[Facade] DataFacadeFactory::get(
  self : DataFacadeFactory[Facade],
  params : @engine_api.BaseParameters,
) -> Facade? {
  if params.exclude.is_empty() {
    return self.facades.get(0).flatten()
  }
  guard self.properties is Some(properties) else { return None }
  let mut mask : @model.ClassData = 0
  for name in params.exclude {
    guard self.name_to_class.get(name) is Some(class_mask) else { return None }
    mask = mask | class_mask
  }
  match properties.classes_are_excludable(mask) {
    Some(slot) => self.facades.get(slot).flatten()
    None => None
  }
}

///|
/// Selects the default facade for a tile request.
pub fn[Facade] DataFacadeFactory::get_tile(
  self : DataFacadeFactory[Facade],
  _params : @engine_api.TileParameters,
) -> Facade? {
  self.facades.get(0).flatten()
}

///|
fn[Properties : @io.Bytewise] read_profile_properties(
  index : @io.SharedDataIndex,
) -> Properties raise {
  let block = "/common/properties"
  let address = index.get_block_ptr(block).reinterpret_as_int64()
  let width = Properties::byte_width()
  if index.get_block_size(block) < width.to_uint64() {
    raise @base.exception("Invalid byte size for \{block}")
  }
  let bytes = Bytes::make(width, 0)
  @sys.shm_read(address, 0, bytes, width)
  @io.Bytewise::from_bytes(bytes[:])
}

///|
fn exclude_index(prefix : String) -> Int32 raise {
  guard prefix.rev_find("/") is Some(separator) else {
    raise @base.exception("Invalid exclude metric path \{prefix}")
  }
  let suffix = prefix[separator + 1:].trim_start(chars=" \t\n\r\u000B\u000C")
  // Parse the initial signed decimal integer. A suffix after its digits is allowed.
  let mut end = if suffix.has_prefix("+") || suffix.has_prefix("-") {
    1
  } else {
    0
  }
  while end < suffix.length() &&
        suffix[end] >= b'0'.to_uint16() &&
        suffix[end] <= b'9'.to_uint16() {
    end = end + 1
  }
  @string.parse_int(suffix[:end], radix=10) catch {
    _ => raise @base.exception("Invalid exclude metric index in \{prefix}")
  }
}
