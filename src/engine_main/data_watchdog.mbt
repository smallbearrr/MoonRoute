// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/data_watchdog.hpp

///|
/// Watches the static and updatable regions for one shared-memory dataset.
/// Each query checks for updates before selecting a facade.
pub struct DataWatchdog[Facade] {
  priv monitor : @storage.SharedMonitor[@io.SharedRegionRegister]
  priv static_id : @io.RegionID
  priv updatable_id : @io.RegionID
  priv algorithm : @engine_types.Algorithm
  priv build_facade : (
    &@engine_datafacade.ContiguousBlockAllocator,
    String,
    Int32,
  ) -> Facade raise
  priv mut data : WatchdogData[Facade]?
}

///|
priv struct WatchdogData[Facade] {
  static_region : @io.SharedRegion
  updatable_region : @io.SharedRegion
  factory : DataFacadeFactory[Facade]
}

///|
fn find_watchdog_regions(
  registry : @io.SharedRegionRegister,
  dataset_name : String,
) -> (@io.RegionID, @io.RegionID) raise @base.Exception {
  let static_id = registry.find(dataset_name + "/static")
  let updatable_id = registry.find(dataset_name + "/updatable")
  guard static_id != @io.INVALID_REGION_ID &&
    updatable_id != @io.INVALID_REGION_ID else {
    raise @base.exception(
      "Could not find shared memory region for \"\{dataset_name}/data\". Did you run osrm-datastore?",
    )
  }
  (static_id, updatable_id)
}

///|
fn[Facade] WatchdogData::new(
  static_region : @io.SharedRegion,
  updatable_region : @io.SharedRegion,
  algorithm : @engine_types.Algorithm,
  build_facade : (&@engine_datafacade.ContiguousBlockAllocator, String, Int32) -> Facade raise,
) -> WatchdogData[Facade] raise {
  let attach = @engine_datafacade.SharedMemoryAllocator::attachment_factory([
    static_region.proj_id,
    updatable_region.proj_id,
  ])
  let allocator = attach()
  errdefer (allocator.close() catch { _ => () })
  let factory = DataFacadeFactory::new_with_slot_builders(
    allocator.get_index(),
    metric => build_facade(allocator, metric, 0),
    (metric, slot) => {
      // Lazy reads run under the registry lock for the current generation.
      let attached = attach()
      errdefer (attached.close() catch { _ => () })
      let facade = build_facade(attached, metric, slot)
      attached.close()
      facade
    },
    algorithm~,
  )
  // Facades own decoded copies of the shared blocks. Releasing the mappings
  // here lets the datastore retire old segments even between queries.
  allocator.close()
  { static_region, updatable_region, factory, }
}

///|
fn[Facade] DataWatchdog::new(
  dataset_name : String,
  algorithm : @engine_types.Algorithm,
  build_facade : (&@engine_datafacade.ContiguousBlockAllocator, String, Int32) -> Facade raise,
) -> DataWatchdog[Facade] raise {
  let monitor : @storage.SharedMonitor[@io.SharedRegionRegister] = @storage.SharedMonitor::open()
  errdefer (monitor.close() catch { _ => () })
  let lock = monitor.get_mutex()
  lock.lock()
  defer (lock.unlock() catch { _ => () })
  let registry = monitor.read_data()
  let (static_id, updatable_id) = find_watchdog_regions(registry, dataset_name)
  let data = WatchdogData::new(
    registry.get_region(static_id),
    registry.get_region(updatable_id),
    algorithm,
    build_facade,
  )
  {
    monitor,
    static_id,
    updatable_id,
    algorithm,
    build_facade,
    data: Some(data),
  }
}

///|
fn watchdog_algorithm(
  identifier : String,
) -> @engine_types.Algorithm raise @base.Exception {
  for algorithm in @engine_types.algorithms() {
    if @engine_types.identifier(algorithm) == identifier {
      return algorithm
    }
  }
  raise @base.exception("Unknown routing algorithm \{identifier}")
}

///|
pub fn DataWatchdog::new_ch(
  dataset_name : String,
) -> DataWatchdog[
  @engine_datafacade.ContiguousInternalMemoryDataFacade[
    @engine_datafacade.ContiguousInternalMemoryCHAlgorithmDataFacade,
  ],
] raise {
  DataWatchdog::new(
    dataset_name,
    watchdog_algorithm("ch"),
    @engine_datafacade.ContiguousInternalMemoryDataFacade::new_ch,
  )
}

///|
pub fn DataWatchdog::new_mld(
  dataset_name : String,
) -> DataWatchdog[
  @engine_datafacade.ContiguousInternalMemoryDataFacade[
    @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
  ],
] raise {
  DataWatchdog::new(
    dataset_name,
    watchdog_algorithm("mld"),
    @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld,
  )
}

///|
fn[Facade] WatchdogData::update(
  self : WatchdogData[Facade],
  static_region : @io.SharedRegion,
  updatable_region : @io.SharedRegion,
  algorithm : @engine_types.Algorithm,
  build_facade : (&@engine_datafacade.ContiguousBlockAllocator, String, Int32) -> Facade raise,
) -> WatchdogData[Facade] raise {
  let static_changed = static_region.timestamp != self.static_region.timestamp
  let updatable_changed = updatable_region.timestamp !=
    self.updatable_region.timestamp
  if !static_changed && !updatable_changed {
    return self
  }
  let static_region = if static_changed {
    static_region
  } else {
    self.static_region
  }
  let updatable_region = if updatable_changed {
    updatable_region
  } else {
    self.updatable_region
  }
  let updated = WatchdogData::new(
    static_region, updatable_region, algorithm, build_facade,
  )
  @base.Log::new(@base.LogInfo)
  .write(
    "updated facade to regions \{static_region.proj_id.to_int()} and \{updatable_region.proj_id.to_int()} with timestamps \{static_region.timestamp} and \{updatable_region.timestamp}",
  )
  .flush()
  updated
}

///|
fn[Facade, Result] DataWatchdog::with_current_factory(
  self : DataWatchdog[Facade],
  select : (DataFacadeFactory[Facade]) -> Result raise,
) -> Result raise {
  guard self.data is Some(current) else {
    raise @base.exception("DataWatchdog is closed")
  }
  // Serialize publication and attachment across datastore and engine processes.
  let lock = self.monitor.get_mutex()
  lock.lock()
  defer (lock.unlock() catch { _ => () })
  let registry = self.monitor.read_data()
  let updated = current.update(
    registry.get_region(self.static_id),
    registry.get_region(self.updatable_id),
    self.algorithm,
    self.build_facade,
  )
  self.data = Some(updated)
  select(updated.factory)
}

///|
/// Selects the facade for a base request, including its requested exclusions.
pub fn[Facade] DataWatchdog::get(
  self : DataWatchdog[Facade],
  params : @engine_api.BaseParameters,
) -> Facade? raise {
  self.with_current_factory(factory => factory.get_or_raise(params))
}

///|
/// Selects the default facade for a tile request.
pub fn[Facade] DataWatchdog::get_tile(
  self : DataWatchdog[Facade],
  params : @engine_api.TileParameters,
) -> Facade? raise {
  self.with_current_factory(factory => factory.get_tile(params))
}

///|
/// Releases the registry mapping. Already returned facades remain usable.
pub fn[Facade] DataWatchdog::close(self : DataWatchdog[Facade]) -> Unit raise {
  if self.data is Some(_) {
    self.monitor.close()
    self.data = None
    @base.Log::new(@base.LogInfo).write("DataWatchdog stopped").flush()
  }
}
