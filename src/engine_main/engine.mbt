// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/engine.hpp

///|
pub(open) trait EngineInterface {
  fn close(Self) -> Unit raise
  fn route(Self, @engine_api.RouteParameters, @ref.Ref[@engine_api.ResultT]) -> @base.Status raise
  fn table(Self, @engine_api.TableParameters, @ref.Ref[@engine_api.ResultT]) -> @base.Status raise
  fn nearest(Self, @engine_api.NearestParameters, @ref.Ref[@engine_api.ResultT]) -> @base.Status raise
  fn trip(Self, @engine_api.TripParameters, @ref.Ref[@engine_api.ResultT]) -> @base.Status raise
  fn matching(Self, @engine_api.MatchParameters, @ref.Ref[@engine_api.ResultT]) -> @base.Status raise
  fn tile(Self, @engine_api.TileParameters, @ref.Ref[@engine_api.ResultT]) -> @base.Status raise
}

///|
type CHFacade = Facade[
  @engine_datafacade.ContiguousInternalMemoryCHAlgorithmDataFacade,
]

///|
type MLDFacade = Facade[
  @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
]

///|
priv enum EngineProvider {
  CHWatching(WatchingProvider[CHFacade])
  CHExternal(ExternalProvider[CHFacade])
  CHImmutable(ImmutableProvider[CHFacade])
  MLDWatching(WatchingProvider[MLDFacade])
  MLDExternal(ExternalProvider[MLDFacade])
  MLDImmutable(ImmutableProvider[MLDFacade])
}

///|
priv enum EngineBackend {
  CH(EngineProvider, @engine_types.CHSearchEngineData)
  MLD(EngineProvider, @engine_types.MLDSearchEngineData)
}

///|
pub struct Engine {
  priv backend : EngineBackend
  priv route_plugin : @engine_plugins.ViaRoutePlugin
  priv table_plugin : @engine_plugins.TablePlugin
  priv nearest_plugin : @engine_plugins.NearestPlugin
  priv trip_plugin : @engine_plugins.TripPlugin
  priv match_plugin : @engine_plugins.MatchPlugin
  priv tile_plugin : @engine_plugins.TilePlugin
}

///|
fn engine_algorithm(identifier : String) -> @engine_types.Algorithm raise {
  for algorithm in @engine_types.algorithms() {
    if @engine_types.identifier(algorithm) == identifier {
      return algorithm
    }
  }
  raise @base.exception("Unknown routing algorithm {identifier}")
}

///|
pub fn Engine::new(config : EngineConfig) -> Engine raise {
  let backend = match config.algorithm {
    CH => {
      let algorithm = engine_algorithm("ch")
      let provider = if config.use_shared_memory {
        CHWatching(
          WatchingProvider::new(config.dataset_name, algorithm, (
            owner,
            metric,
            slot,
          ) => {
            @engine_datafacade.ContiguousInternalMemoryDataFacade::new_ch(
              owner, metric, slot,
            )
          }),
        )
      } else if !config.memory_file.is_empty() || config.use_mmap {
        CHExternal(
          ExternalProvider::new(
            config.storage_config,
            (owner, metric, slot) => {
              @engine_datafacade.ContiguousInternalMemoryDataFacade::new_ch(
                owner, metric, slot,
              )
            },
            algorithm~,
          ),
        )
      } else {
        CHImmutable(
          ImmutableProvider::new(
            config.storage_config,
            (owner, metric, slot) => {
              @engine_datafacade.ContiguousInternalMemoryDataFacade::new_ch(
                owner, metric, slot,
              )
            },
            algorithm~,
          ),
        )
      }
      EngineBackend::CH(provider, @engine_types.CHSearchEngineData::new())
    }
    MLD => {
      let algorithm = engine_algorithm("mld")
      let provider = if config.use_shared_memory {
        MLDWatching(
          WatchingProvider::new(config.dataset_name, algorithm, (
            owner,
            metric,
            slot,
          ) => {
            @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
              owner, metric, slot,
            )
          }),
        )
      } else if !config.memory_file.is_empty() || config.use_mmap {
        MLDExternal(
          ExternalProvider::new(
            config.storage_config,
            (owner, metric, slot) => {
              @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
                owner, metric, slot,
              )
            },
            algorithm~,
          ),
        )
      } else {
        MLDImmutable(
          ImmutableProvider::new(
            config.storage_config,
            (owner, metric, slot) => {
              @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
                owner, metric, slot,
              )
            },
            algorithm~,
          ),
        )
      }
      EngineBackend::MLD(provider, @engine_types.MLDSearchEngineData::new())
    }
  }
  {
    backend,
    route_plugin: @engine_plugins.ViaRoutePlugin::new(
      config.max_locations_viaroute,
      config.max_alternatives,
      default_radius=config.default_radius,
    ),
    table_plugin: @engine_plugins.TablePlugin::new(
      config.max_locations_distance_table,
      default_radius=config.default_radius,
    ),
    nearest_plugin: @engine_plugins.NearestPlugin::new(
      config.max_results_nearest,
      config.max_locations_nearest,
      default_radius=config.default_radius,
    ),
    trip_plugin: @engine_plugins.TripPlugin::new(
      config.max_locations_trip,
      default_radius=config.default_radius,
    ),
    match_plugin: @engine_plugins.MatchPlugin::new(
      config.max_locations_map_matching,
      config.max_radius_map_matching,
      default_radius=config.default_radius,
    ),
    tile_plugin: @engine_plugins.TilePlugin::new(),
  }
}

///|
fn ch_facade(
  provider : EngineProvider,
  params : @engine_api.BaseParameters,
) -> CHFacade? raise {
  match provider {
    CHWatching(provider) => {
      let factory = provider.watchdog.refresh()
      factory.get(params)
    }
    CHExternal(provider) => provider.factory.get(params)
    CHImmutable(provider) => provider.factory.get(params)
    _ => None
  }
}

///|
fn mld_facade(
  provider : EngineProvider,
  params : @engine_api.BaseParameters,
) -> MLDFacade? raise {
  match provider {
    MLDWatching(provider) => {
      let factory = provider.watchdog.refresh()
      factory.get(params)
    }
    MLDExternal(provider) => provider.factory.get(params)
    MLDImmutable(provider) => provider.factory.get(params)
    _ => None
  }
}

///|
fn ch_tile_facade(
  provider : EngineProvider,
  params : @engine_api.TileParameters,
) -> CHFacade? raise {
  match provider {
    CHWatching(provider) => {
      let factory = provider.watchdog.refresh()
      factory.get_tile(params)
    }
    CHExternal(provider) => provider.factory.get_tile(params)
    CHImmutable(provider) => provider.factory.get_tile(params)
    _ => None
  }
}

///|
fn mld_tile_facade(
  provider : EngineProvider,
  params : @engine_api.TileParameters,
) -> MLDFacade? raise {
  match provider {
    MLDWatching(provider) => {
      let factory = provider.watchdog.refresh()
      factory.get_tile(params)
    }
    MLDExternal(provider) => provider.factory.get_tile(params)
    MLDImmutable(provider) => provider.factory.get_tile(params)
    _ => None
  }
}

///|
fn Engine::algorithms(
  self : Engine,
  params : @engine_api.BaseParameters,
) -> @routing.RoutingAlgorithms raise {
  match self.backend {
    CH(provider, heaps) =>
      @routing.RoutingAlgorithms::new_ch(heaps, ch_facade(provider, params))
    MLD(provider, heaps) =>
      @routing.RoutingAlgorithms::new_mld(heaps, mld_facade(provider, params))
  }
}

///|
fn Engine::tile_algorithms(
  self : Engine,
  params : @engine_api.TileParameters,
) -> @routing.RoutingAlgorithms raise {
  match self.backend {
    CH(provider, heaps) =>
      @routing.RoutingAlgorithms::new_ch(
        heaps,
        ch_tile_facade(provider, params),
      )
    MLD(provider, heaps) =>
      @routing.RoutingAlgorithms::new_mld(
        heaps,
        mld_tile_facade(provider, params),
      )
  }
}

///|
pub impl EngineInterface for Engine with fn route(self, params, result) {
  let algorithms = self.algorithms(params.base)
  self.route_plugin.handle_request(algorithms, params, result)
}

///|
pub impl EngineInterface for Engine with fn table(self, params, result) {
  let algorithms = self.algorithms(params.base)
  self.table_plugin.handle_request(algorithms, params, result)
}

///|
pub impl EngineInterface for Engine with fn nearest(self, params, result) {
  let algorithms = self.algorithms(params.base)
  self.nearest_plugin.handle_request(algorithms, params, result)
}

///|
pub impl EngineInterface for Engine with fn trip(self, params, result) {
  let algorithms = self.algorithms(params.route.base)
  self.trip_plugin.handle_request(algorithms, params, result)
}

///|
pub impl EngineInterface for Engine with fn matching(self, params, result) {
  let algorithms = self.algorithms(params.route.base)
  self.match_plugin.handle_request(algorithms, params, result)
}

///|
pub impl EngineInterface for Engine with fn tile(self, params, result) {
  let algorithms = self.tile_algorithms(params)
  self.tile_plugin.handle_request(algorithms, params, result)
}

///|
pub impl EngineInterface for Engine with fn close(self) {
  Engine::close(self)
}

///|
pub fn Engine::close(self : Engine) -> Unit raise {
  match self.backend {
    CH(provider, _) => close_engine_provider(provider)
    MLD(provider, _) => close_engine_provider(provider)
  }
}

///|
fn close_engine_provider(provider : EngineProvider) -> Unit raise {
  match provider {
    CHWatching(provider) => provider.watchdog.close()
    CHExternal(provider) => provider.allocator.close()
    CHImmutable(provider) => provider.allocator.close()
    MLDWatching(provider) => provider.watchdog.close()
    MLDExternal(provider) => provider.allocator.close()
    MLDImmutable(provider) => provider.allocator.close()
  }
}
