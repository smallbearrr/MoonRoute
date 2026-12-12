// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade_provider.hpp

///|
pub type Facade[AlgorithmFacade] = @engine_datafacade.ContiguousInternalMemoryDataFacade[
  AlgorithmFacade,
]

///|
pub(open) trait DataFacadeProvider {
  fn get(Self, @engine_api.BaseParameters) -> &@engine_datafacade.BaseDataFacade? raise
  fn get_tile(Self, @engine_api.TileParameters) -> &@engine_datafacade.BaseDataFacade? raise
}

///|
pub struct ExternalProvider[Facade] {
  priv factory : DataFacadeFactory[Facade]
  priv allocator : @engine_datafacade.MMapMemoryAllocator
}

///|
pub fn[Facade] ExternalProvider::new(
  config : @storage.StorageConfig,
  build_facade : (@engine_datafacade.MMapMemoryAllocator, String, Int32) -> Facade raise,
  algorithm~ : @engine_types.Algorithm,
) -> ExternalProvider[Facade] raise {
  let allocator = @engine_datafacade.MMapMemoryAllocator::new(config)
  errdefer (allocator.close() catch { _ => () })
  let factory = DataFacadeFactory::new(
    allocator,
    (owner, metric, slot) => build_facade(owner, metric, slot),
    algorithm~,
  )
  { factory, allocator, }
}

///|
fn[Facade : @engine_datafacade.BaseDataFacade] facade_as_base(
  facade : Facade,
) -> &@engine_datafacade.BaseDataFacade {
  let result : &@engine_datafacade.BaseDataFacade = facade
  result
}

///|
pub impl[Facade : @engine_datafacade.BaseDataFacade] DataFacadeProvider for ExternalProvider[
  Facade,
] with fn get(self, params) -> &@engine_datafacade.BaseDataFacade? raise {
  self.factory.get(params).map(facade_as_base)
}

///|
pub impl[Facade : @engine_datafacade.BaseDataFacade] DataFacadeProvider for ExternalProvider[
  Facade,
] with fn get_tile(self, params) -> &@engine_datafacade.BaseDataFacade? raise {
  self.factory.get_tile(params).map(facade_as_base)
}

///|
pub struct ImmutableProvider[Facade] {
  priv factory : DataFacadeFactory[Facade]
  priv allocator : @engine_datafacade.ProcessMemoryAllocator
}

///|
pub fn[Facade] ImmutableProvider::new(
  config : @storage.StorageConfig,
  build_facade : (@engine_datafacade.ProcessMemoryAllocator, String, Int32) -> Facade raise,
  algorithm~ : @engine_types.Algorithm,
) -> ImmutableProvider[Facade] raise {
  let allocator = @engine_datafacade.ProcessMemoryAllocator::new(config)
  errdefer allocator.close()
  let factory = DataFacadeFactory::new(
    allocator,
    (owner, metric, slot) => build_facade(owner, metric, slot),
    algorithm~,
  )
  { factory, allocator, }
}

///|
pub impl[Facade : @engine_datafacade.BaseDataFacade] DataFacadeProvider for ImmutableProvider[
  Facade,
] with fn get(self, params) -> &@engine_datafacade.BaseDataFacade? raise {
  self.factory.get(params).map(facade_as_base)
}

///|
pub impl[Facade : @engine_datafacade.BaseDataFacade] DataFacadeProvider for ImmutableProvider[
  Facade,
] with fn get_tile(self, params) -> &@engine_datafacade.BaseDataFacade? raise {
  self.factory.get_tile(params).map(facade_as_base)
}

///|
pub struct WatchingProvider[Facade] {
  priv watchdog : DataWatchdog[Facade]
}

///|
pub fn[Facade] WatchingProvider::new(
  dataset_name : String,
  algorithm : @engine_types.Algorithm,
  build_facade : (&@engine_datafacade.ContiguousBlockAllocator, String, Int32) -> Facade raise,
) -> WatchingProvider[Facade] raise {
  { watchdog: DataWatchdog::new(dataset_name, algorithm, build_facade), }
}

///|
pub fn[Facade] WatchingProvider::close(
  self : WatchingProvider[Facade],
) -> Unit raise {
  self.watchdog.close()
}

///|
pub impl[Facade : @engine_datafacade.BaseDataFacade] DataFacadeProvider for WatchingProvider[
  Facade,
] with fn get(self, params) -> &@engine_datafacade.BaseDataFacade? raise {
  self.watchdog.get(params).map(facade_as_base)
}

///|
pub impl[Facade : @engine_datafacade.BaseDataFacade] DataFacadeProvider for WatchingProvider[
  Facade,
] with fn get_tile(self, params) -> &@engine_datafacade.BaseDataFacade? raise {
  self.watchdog.get_tile(params).map(facade_as_base)
}
