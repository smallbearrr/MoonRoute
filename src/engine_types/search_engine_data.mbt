///|
// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/search_engine_data.hpp, src/engine/search_engine_data.cpp

///|
#valtype
pub(all) struct HeapData {
  parent : @base.NodeID
}

///|
pub fn HeapData::new(parent : @base.NodeID) -> HeapData {
  { parent, }
}

///|
#valtype
pub(all) struct ManyToManyHeapData {
  parent : @base.NodeID
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  approach : @base.EdgeWeight
}

///|
pub fn ManyToManyHeapData::new(
  parent : @base.NodeID,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  approach : @base.EdgeWeight,
) -> ManyToManyHeapData {
  { parent, duration, distance, approach, }
}

///|
pub fn ManyToManyHeapData::new_with_default_approach(
  parent : @base.NodeID,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
) -> ManyToManyHeapData {
  { parent, duration, distance, approach: @base.to_alias(0), }
}

///|
#valtype
pub(all) struct MultiLayerDijkstraHeapData {
  parent : @base.NodeID
  from_clique_arc : Bool
}

///|
pub fn MultiLayerDijkstraHeapData::new(
  parent : @base.NodeID,
  from_clique_arc : Bool,
) -> MultiLayerDijkstraHeapData {
  { parent, from_clique_arc, }
}

///|
pub fn MultiLayerDijkstraHeapData::new_from_parent(
  parent : @base.NodeID,
) -> MultiLayerDijkstraHeapData {
  { parent, from_clique_arc: false, }
}

///|
#valtype
pub(all) struct MapMatchingMultiLayerDijkstraHeapData {
  parent : @base.NodeID
  from_clique_arc : Bool
  distance : @base.EdgeDistance
}

///|
pub fn MapMatchingMultiLayerDijkstraHeapData::new(
  parent : @base.NodeID,
  from_clique_arc : Bool,
  distance : @base.EdgeDistance,
) -> MapMatchingMultiLayerDijkstraHeapData {
  { parent, from_clique_arc, distance, }
}

///|
pub fn MapMatchingMultiLayerDijkstraHeapData::new_from_parent(
  parent : @base.NodeID,
) -> MapMatchingMultiLayerDijkstraHeapData {
  { parent, from_clique_arc: false, distance: @base.to_alias(0.0), }
}

///|
pub fn MapMatchingMultiLayerDijkstraHeapData::new_with_default_distance(
  parent : @base.NodeID,
  from_clique_arc : Bool,
) -> MapMatchingMultiLayerDijkstraHeapData {
  { parent, from_clique_arc, distance: @base.to_alias(0.0), }
}

///|
// Keep the heap payload inline while retaining its public metric types.
#valtype
pub(all) struct ManyToManyMultiLayerDijkstraHeapData {
  parent : @base.NodeID
  from_clique_arc : Bool
  duration : @base.EdgeDuration
  distance : @base.EdgeDistance
  approach : @base.EdgeWeight
}

///|
pub fn ManyToManyMultiLayerDijkstraHeapData::new(
  parent : @base.NodeID,
  from_clique_arc : Bool,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
  approach : @base.EdgeWeight,
) -> ManyToManyMultiLayerDijkstraHeapData {
  { parent, from_clique_arc, duration, distance, approach, }
}

///|
pub fn ManyToManyMultiLayerDijkstraHeapData::new_from_parent(
  parent : @base.NodeID,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
) -> ManyToManyMultiLayerDijkstraHeapData {
  {
    parent,
    from_clique_arc: false,
    duration,
    distance,
    approach: @base.to_alias(0),
  }
}

///|
pub fn ManyToManyMultiLayerDijkstraHeapData::new_with_default_approach(
  parent : @base.NodeID,
  from_clique_arc : Bool,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
) -> ManyToManyMultiLayerDijkstraHeapData {
  { parent, from_clique_arc, duration, distance, approach: @base.to_alias(0), }
}

///|
#derive(Eq, Hash)
pub(all) struct MLDUnpackingCacheKey {
  source : @base.NodeID
  target : @base.NodeID
  level : @base.LevelID
  cell_id : @base.CellID
}

///|
pub struct MLDUnpackingCacheKeyHash {}

///|
pub fn MLDUnpackingCacheKeyHash::hash(
  _self : MLDUnpackingCacheKeyHash,
  key : MLDUnpackingCacheKey,
) -> UInt64 {
  let mut hash = key.source.to_uint64()
  hash = hash ^
    (key.target.to_uint64() + 0x9e3779b9UL + (hash << 6) + (hash >> 2))
  hash = hash ^
    (key.level.to_uint64() + 0x9e3779b9UL + (hash << 6) + (hash >> 2))
  hash = hash ^
    (key.cell_id.to_uint64() + 0x9e3779b9UL + (hash << 6) + (hash >> 2))
  hash
}

///|
pub(all) struct MLDUnpackingCacheValue {
  nodes : Array[@base.NodeID]
  edges : Array[@base.EdgeID]
}

///|
pub let kPerEntryOverhead : Int32 = 96

///|
pub struct MLDUnpackingCacheCostFn {}

///|
pub fn mld_unpacking_cache_cost(value : MLDUnpackingCacheValue) -> Int32 {
  16 +
  48 +
  value.nodes.capacity() * 4 +
  value.edges.capacity() * 4 +
  kPerEntryOverhead
}

///|
pub fn MLDUnpackingCacheCostFn::call(
  _self : MLDUnpackingCacheCostFn,
  value : MLDUnpackingCacheValue,
) -> Int32 {
  mld_unpacking_cache_cost(value)
}

///|
pub type MLDUnpackingCache = @ds.BrowseResistantCache[
  MLDUnpackingCacheKey,
  MLDUnpackingCacheValue,
]

///|
pub type MLDQueryHeap = @ds.QueryHeap[
  @base.NodeID,
  @base.EdgeWeight,
  MultiLayerDijkstraHeapData,
]

///|
pub type ManyToManyMLDQueryHeap = @ds.QueryHeap[
  @base.NodeID,
  @base.EdgeWeight,
  ManyToManyMultiLayerDijkstraHeapData,
]

///|
pub type MapMatchingQueryHeap = @ds.QueryHeap[
  @base.NodeID,
  @base.EdgeWeight,
  MapMatchingMultiLayerDijkstraHeapData,
]

///|
pub type QueryHeap = @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, HeapData]

///|
pub type ManyToManyQueryHeap = @ds.QueryHeap[
  @base.NodeID,
  @base.EdgeWeight,
  ManyToManyHeapData,
]

///|
pub type SearchEngineHeapPtr = QueryHeap?

///|
pub type ManyToManyHeapPtr = ManyToManyQueryHeap?

///|
pub type MapMatchingHeapPtr = MapMatchingQueryHeap?

///|
pub type UnpackingCachePtr = MLDUnpackingCache?

///|
pub(all) struct CHSearchEngineData {
  mut forward_heap_1 : QueryHeap?
  mut reverse_heap_1 : QueryHeap?
  mut forward_heap_2 : QueryHeap?
  mut reverse_heap_2 : QueryHeap?
  mut forward_heap_3 : QueryHeap?
  mut reverse_heap_3 : QueryHeap?
  mut many_to_many_heap : ManyToManyQueryHeap?
  mut map_matching_forward_heap_1 : QueryHeap?
  mut map_matching_reverse_heap_1 : QueryHeap?
}

///|
pub fn CHSearchEngineData::new() -> CHSearchEngineData {
  {
    forward_heap_1: None,
    reverse_heap_1: None,
    forward_heap_2: None,
    reverse_heap_2: None,
    forward_heap_3: None,
    reverse_heap_3: None,
    many_to_many_heap: None,
    map_matching_forward_heap_1: None,
    map_matching_reverse_heap_1: None,
  }
}

///|
fn new_ch_query_heap(number_of_nodes : Int32) -> QueryHeap {
  @ds.QueryHeap::new(number_of_nodes)
}

///|
fn new_ch_many_to_many_query_heap(
  number_of_nodes : Int32,
) -> ManyToManyQueryHeap {
  @ds.QueryHeap::new(number_of_nodes)
}

///|
pub fn CHSearchEngineData::initialize_or_clear_first_thread_local_storage(
  self : CHSearchEngineData,
  number_of_nodes : Int32,
) -> Unit {
  match self.forward_heap_1 {
    Some(heap) => heap.clear()
    None => self.forward_heap_1 = Some(new_ch_query_heap(number_of_nodes))
  }
  match self.reverse_heap_1 {
    Some(heap) => heap.clear()
    None => self.reverse_heap_1 = Some(new_ch_query_heap(number_of_nodes))
  }
}

///|
pub fn CHSearchEngineData::initialize_or_clear_second_thread_local_storage(
  self : CHSearchEngineData,
  number_of_nodes : Int32,
) -> Unit {
  match self.forward_heap_2 {
    Some(heap) => heap.clear()
    None => self.forward_heap_2 = Some(new_ch_query_heap(number_of_nodes))
  }
  match self.reverse_heap_2 {
    Some(heap) => heap.clear()
    None => self.reverse_heap_2 = Some(new_ch_query_heap(number_of_nodes))
  }
}

///|
pub fn CHSearchEngineData::initialize_or_clear_third_thread_local_storage(
  self : CHSearchEngineData,
  number_of_nodes : Int32,
) -> Unit {
  match self.forward_heap_3 {
    Some(heap) => heap.clear()
    None => self.forward_heap_3 = Some(new_ch_query_heap(number_of_nodes))
  }
  match self.reverse_heap_3 {
    Some(heap) => heap.clear()
    None => self.reverse_heap_3 = Some(new_ch_query_heap(number_of_nodes))
  }
}

///|
pub fn CHSearchEngineData::initialize_or_clear_many_to_many_thread_local_storage(
  self : CHSearchEngineData,
  number_of_nodes : Int32,
) -> Unit {
  match self.many_to_many_heap {
    Some(heap) => heap.clear()
    None =>
      self.many_to_many_heap = Some(
        new_ch_many_to_many_query_heap(number_of_nodes),
      )
  }
}

///|
pub fn CHSearchEngineData::initialize_or_clear_map_matching_thread_local_storage(
  self : CHSearchEngineData,
  number_of_nodes : Int32,
) -> Unit {
  match self.map_matching_forward_heap_1 {
    Some(heap) => heap.clear()
    None =>
      self.map_matching_forward_heap_1 = Some(
        new_ch_query_heap(number_of_nodes),
      )
  }
  match self.map_matching_reverse_heap_1 {
    Some(heap) => heap.clear()
    None =>
      self.map_matching_reverse_heap_1 = Some(
        new_ch_query_heap(number_of_nodes),
      )
  }
}

///|
pub(all) struct MLDSearchEngineData {
  mut forward_heap_1 : MLDQueryHeap?
  mut reverse_heap_1 : MLDQueryHeap?
  mut many_to_many_heap : ManyToManyMLDQueryHeap?
  mut map_matching_forward_heap_1 : MapMatchingQueryHeap?
  mut map_matching_reverse_heap_1 : MapMatchingQueryHeap?
  mut unpacking_cache : MLDUnpackingCache?
  mut unpacking_cache_node_count : Int32
  mut unpacking_cache_edge_count : Int32
}

///|
pub fn MLDSearchEngineData::new() -> MLDSearchEngineData {
  {
    forward_heap_1: None,
    reverse_heap_1: None,
    many_to_many_heap: None,
    map_matching_forward_heap_1: None,
    map_matching_reverse_heap_1: None,
    unpacking_cache: None,
    unpacking_cache_node_count: 0,
    unpacking_cache_edge_count: 0,
  }
}

///|
fn new_mld_index_storage(
  number_of_nodes : Int32,
  number_of_boundary_nodes : Int32,
) -> @ds.QueryHeapIndexStorage[@base.NodeID] {
  let base : @ds.LinearHashStorage[@base.NodeID, Int32] = @ds.LinearHashStorage::new(
    number_of_nodes.max(8).next_power_of_two(),
    -1,
  )
  let overlay : @ds.ArrayStorage[@base.NodeID] = @ds.ArrayStorage::new(
    number_of_boundary_nodes,
  )
  let levels : @ds.TwoLevelStorage[@base.NodeID] = @ds.TwoLevelStorage::new_with_storages(
    number_of_boundary_nodes,
    {
      peek_index: node => base.peek_index(node),
      set: (node, index) => base.set(node, index),
      clear: () => base.clear(),
    },
    overlay.as_index_storage(),
  )
  levels.as_index_storage()
}

///|
pub fn MLDSearchEngineData::initialize_or_clear_first_thread_local_storage(
  self : MLDSearchEngineData,
  number_of_nodes : Int32,
  number_of_boundary_nodes : Int32,
) -> Unit {
  self.forward_heap_1 = match self.forward_heap_1 {
    Some(heap) => {
      heap.clear()
      Some(heap)
    }
    None =>
      Some(
        MLDQueryHeap::new_with_index_storage(
          new_mld_index_storage(number_of_nodes, number_of_boundary_nodes),
        ),
      )
  }
  self.reverse_heap_1 = match self.reverse_heap_1 {
    Some(heap) => {
      heap.clear()
      Some(heap)
    }
    None =>
      Some(
        MLDQueryHeap::new_with_index_storage(
          new_mld_index_storage(number_of_nodes, number_of_boundary_nodes),
        ),
      )
  }
}

///|
pub fn MLDSearchEngineData::initialize_or_clear_many_to_many_thread_local_storage(
  self : MLDSearchEngineData,
  number_of_nodes : Int32,
  number_of_boundary_nodes : Int32,
) -> Unit {
  self.many_to_many_heap = match self.many_to_many_heap {
    Some(heap) => {
      heap.clear()
      Some(heap)
    }
    None =>
      Some(
        ManyToManyMLDQueryHeap::new_with_index_storage(
          new_mld_index_storage(number_of_nodes, number_of_boundary_nodes),
        ),
      )
  }
}

///|
pub fn MLDSearchEngineData::initialize_or_clear_map_matching_thread_local_storage(
  self : MLDSearchEngineData,
  number_of_nodes : Int32,
  number_of_boundary_nodes : Int32,
) -> Unit {
  self.map_matching_forward_heap_1 = match self.map_matching_forward_heap_1 {
    Some(heap) => {
      heap.clear()
      Some(heap)
    }
    None =>
      Some(
        MapMatchingQueryHeap::new_with_index_storage(
          new_mld_index_storage(number_of_nodes, number_of_boundary_nodes),
        ),
      )
  }
  self.map_matching_reverse_heap_1 = match self.map_matching_reverse_heap_1 {
    Some(heap) => {
      heap.clear()
      Some(heap)
    }
    None =>
      Some(
        MapMatchingQueryHeap::new_with_index_storage(
          new_mld_index_storage(number_of_nodes, number_of_boundary_nodes),
        ),
      )
  }
}

///|
pub fn MLDSearchEngineData::initialize_unpacking_cache(
  self : MLDSearchEngineData,
  number_of_nodes : Int32,
  number_of_edges : Int32,
) -> Unit {
  if self.unpacking_cache is Some(_) &&
    self.unpacking_cache_node_count == number_of_nodes &&
    self.unpacking_cache_edge_count == number_of_edges {
    return
  }
  let graph_memory = number_of_nodes * 16 + number_of_edges * 10
  let total_budget = (graph_memory.to_double() * 0.10).to_int()
  let l1_budget = (total_budget.to_double() * 0.20).to_int()
  let l2_budget = (total_budget.to_double() * 0.80).to_int()
  self.unpacking_cache = Some(
    MLDUnpackingCache::new(l1_budget, l2_budget, value => {
      mld_unpacking_cache_cost(value)
    }),
  )
  self.unpacking_cache_node_count = number_of_nodes
  self.unpacking_cache_edge_count = number_of_edges
}

///|
pub(all) enum SearchEngineData {
  CH(CHSearchEngineData)
  MLD(MLDSearchEngineData)
}
