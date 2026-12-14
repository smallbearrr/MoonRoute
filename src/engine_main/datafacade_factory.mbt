// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade_factory.hpp

///|
/// `Facade` is the concrete facade type for the selected algorithm.
pub struct DataFacadeFactory[Facade] {
  priv facades : Array[Facade?]
  priv available : Array[Bool]
  priv build_facade : ((String, Int32) -> Facade raise)?
  priv metric_name : String
  priv name_to_class : Map[String, @model.ClassData]
  priv properties : @model.ProfileProperties?
}

///|
pub fn[Facade] DataFacadeFactory::default() -> DataFacadeFactory[Facade] {
  {
    facades: [],
    available: [],
    build_facade: None,
    metric_name: "",
    name_to_class: Map([]),
    properties: None,
  }
}

///|
/// Builds the default facade and loads exclusions on demand when the allocator
/// shares facade data. Builders without shared data report errors eagerly.
pub fn[Allocator : @engine_datafacade.ContiguousBlockAllocator, Facade] DataFacadeFactory::new(
  allocator : Allocator,
  build_facade : (Allocator, String, Int32) -> Facade raise,
  algorithm~ : @engine_types.Algorithm,
) -> DataFacadeFactory[Facade] raise {
  let factory = DataFacadeFactory::new_with_slot_builders(
    allocator.get_index(),
    metric => build_facade(allocator, metric, 0),
    (metric, slot) => build_facade(allocator, metric, slot),
    algorithm~,
  )
  if allocator.get_facade_cache() is Some(_) {
    return factory
  }
  // Preserve construction-time errors for independent facade builders.
  for slot, available in factory.available {
    if available {
      ignore(factory.load_slot(slot))
    }
  }
  { ..factory, build_facade: None, }
}

///|
fn[Facade] DataFacadeFactory::new_with_slot_builders(
  index : @io.SharedDataIndex,
  build_default : (String) -> Facade raise,
  build_exclusion : (String, Int32) -> Facade raise,
  algorithm~ : @engine_types.Algorithm,
) -> DataFacadeFactory[Facade] raise {
  let properties : @model.ProfileProperties = read_profile_properties(index)
  let metric_name = properties.get_weight_name()
  if !@engine_types.has_exclude_flags(algorithm) {
    return DataFacadeFactory::with_default(build_default(metric_name))
  }
  let identifier = @engine_types.identifier(algorithm)
  let prefixes = index.list("/\{identifier}/metrics/\{metric_name}/exclude/")
  if prefixes.is_empty() {
    let name = @engine_types.name(algorithm)
    raise @base.exception(
      "Could not find any metrics for \{name} in the data. Did you load the right dataset?",
    )
  }
  let slots = Array::make(properties.excludable_classes.length(), false)
  for prefix in prefixes {
    let slot = exclude_index(prefix)
    guard slot >= 0 && slot < slots.length() else {
      raise @base.exception("Invalid exclude metric index in \{prefix}")
    }
    slots[slot] = true
  }
  let facades = Array::make(slots.length(), None)
  guard slots.get(0) == Some(true) else {
    raise @base.exception("Could not find default exclusion metric in the data")
  }
  facades[0] = Some(build_default(metric_name))
  let name_to_class = Map([])
  for class_index, name in properties.class_names {
    if !name.is_empty() {
      name_to_class[name] = @model.getClassData(class_index)
    }
  }
  {
    facades,
    available: slots,
    build_facade: Some(build_exclusion),
    metric_name,
    name_to_class,
    properties: Some(properties),
  }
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
  DataFacadeFactory::with_default(
    build_facade(allocator, properties.get_weight_name(), 0),
  )
}

///|
fn[Facade] DataFacadeFactory::with_default(facade : Facade) -> Self[Facade] {
  {
    facades: [Some(facade)],
    available: [true],
    build_facade: None,
    metric_name: "",
    name_to_class: Map([]),
    properties: None,
  }
}

///|
/// Selects the facade for a base request, including its requested exclusions.
/// A failed lazy build returns None and can be retried on the next lookup.
pub fn[Facade] DataFacadeFactory::get(
  self : DataFacadeFactory[Facade],
  params : @engine_api.BaseParameters,
) -> Facade? {
  self.get_or_raise(params) catch {
    _ => None
  }
}

///|
// Engine providers can report lazy loading errors through their existing
// raising interface. A failed build leaves the slot empty for a later retry.
fn[Facade] DataFacadeFactory::get_or_raise(
  self : DataFacadeFactory[Facade],
  params : @engine_api.BaseParameters,
) -> Facade? raise {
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
    Some(slot) if self.available.get(slot) == Some(true) => self.load_slot(slot)
    _ => None
  }
}

///|
fn[Facade] DataFacadeFactory::load_slot(
  self : DataFacadeFactory[Facade],
  slot : Int32,
) -> Facade? raise {
  if self.facades[slot] is None && self.build_facade is Some(build) {
    let facade = build(self.metric_name, slot)
    self.facades[slot] = Some(facade)
  }
  self.facades[slot]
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
