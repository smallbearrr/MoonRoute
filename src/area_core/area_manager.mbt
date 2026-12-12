// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/area_manager.hpp, src/extractor/area/area_manager.cpp

///|
pub struct AreaManagerHooks {
  assembler_config : @osmium.AssemblerConfig
  registered_closed_ways : Array[Int64]
  seen_ways : Map[Int64, @osmium.Way]
  output : @osmium.Buffer
  node_ids : Array[Int64]
}

///|
pub impl @osmium.RelationsManagerHooks for AreaManagerHooks with fn after_way(
  self,
  way,
) {
  self.seen_ways[way.id] = way
  if self.registered_closed_ways.binary_search(way.id) is Ok(_) {
    for node in way.nodes {
      if !self.node_ids.contains(node.ref) {
        self.node_ids.push(node.ref)
      }
    }
    let assembler = @osmium.Assembler::new(self.assembler_config)
    ignore(assembler.assemble_way(way, self.output))
  }
}

///|
pub impl @osmium.RelationsManagerHooks for AreaManagerHooks with fn complete_relation(
  self,
  relation,
) {
  let ways : Array[@osmium.Way] = []
  for relation_member in relation.members {
    if relation_member.ref != 0L {
      match self.seen_ways.get(relation_member.ref) {
        Some(way) => {
          ways.push(way)
          for node in way.nodes {
            if !self.node_ids.contains(node.ref) {
              self.node_ids.push(node.ref)
            }
          }
        }
        None => ()
      }
    }
  }
  let assembler = @osmium.Assembler::new(self.assembler_config)
  ignore(assembler.assemble_relation(relation, ways, self.output)) catch {
    _ => ()
  }
}

///|
pub struct AreaManagerHandler {
  priv relations_handler : @osmium.RelationsHandler[AreaManagerHooks]
  priv seen_ways : Map[Int64, @osmium.Way]
}

///|
pub impl @osmium.Handler for AreaManagerHandler with fn node(self, node) {
  @osmium.Handler::node(self.relations_handler, node)
}

///|
pub impl @osmium.Handler for AreaManagerHandler with fn way(self, way) {
  self.seen_ways[way.id] = way
  @osmium.Handler::way(self.relations_handler, way)
}

///|
pub impl @osmium.Handler for AreaManagerHandler with fn relation(self, relation) {
  @osmium.Handler::relation(self.relations_handler, relation)
}

///|
pub impl @osmium.Handler for AreaManagerHandler with fn area(self, area) {
  @osmium.Handler::area(self.relations_handler, area)
}

///|
pub struct AreaManager {
  priv assembler_config : @osmium.AssemblerConfig
  priv mut algorithm_name : String
  priv mut enabled : Bool
  priv seen_ways : Map[Int64, @osmium.Way]
  priv hooks : AreaManagerHooks
  priv relations_manager : @osmium.RelationsManager[AreaManagerHooks]
  pub relations_stash : @osm_ext.ExtractionRelationContainer
  priv output : @osmium.Buffer
  pub mut number_of_ways : Int32
  pub mut number_of_relations : Int32
  pub registered_closed_ways : Array[Int64]
  pub m_way_relation : Map[Int64, Int64]
  pub m_node_relation : Map[Int64, Int64]
  pub node_ids : Array[Int64]
}

///|
pub fn AreaManager::new(
  relations_stash : @osm_ext.ExtractionRelationContainer,
) -> AreaManager {
  let assembler_config = @osmium.AssemblerConfig::new()
  assembler_config.debug_level = 0
  let registered_closed_ways : Array[Int64] = []
  let seen_ways : Map[Int64, @osmium.Way] = {}
  let output = @osmium.Buffer::new()
  let node_ids : Array[Int64] = []
  let hooks = AreaManagerHooks::{
    assembler_config,
    registered_closed_ways,
    seen_ways,
    output,
    node_ids,
  }
  {
    assembler_config,
    algorithm_name: "",
    enabled: false,
    seen_ways,
    hooks,
    relations_manager: @osmium.RelationsManager::new(hooks),
    relations_stash,
    output,
    number_of_ways: 0,
    number_of_relations: 0,
    registered_closed_ways,
    m_way_relation: {},
    m_node_relation: {},
    node_ids,
  }
}

///|
pub fn AreaManager::handler(self : AreaManager) -> AreaManagerHandler {
  {
    relations_handler: self.relations_manager.handler(),
    seen_ways: self.seen_ways,
  }
}

///|
pub fn AreaManager::init(self : AreaManager, algorithm_name : String) -> Unit {
  if !self.enabled {
    self.algorithm_name = algorithm_name
    self.enabled = true
  }
}

///|
pub fn AreaManager::way(self : AreaManager, way : @osmium.Way) -> Unit {
  if !way.ends_have_same_id() {
    return
  }
  self.registered_closed_ways.push(way.id)
  self.number_of_ways += 1
}

///|
pub fn AreaManager::relation(
  self : AreaManager,
  relation : @osmium.Relation,
) -> Unit {
  if relation.tags.get_value_by_key("type") != Some("multipolygon") {
    return
  }
  self.relations_stash.add_relation(relation)
  let handle = self.relations_manager.add_relation(relation)
  self.number_of_relations += 1
  for ordinal, member in relation.members {
    match member.member_type {
      Node => {
        self.m_node_relation[member.ref] = relation.id
        self.relations_manager.track_member(
          handle,
          @osmium.ItemType::Node,
          member.ref,
          ordinal,
        )
      }
      Way => {
        self.m_way_relation[member.ref] = relation.id
        self.relations_manager.track_member(
          handle,
          @osmium.ItemType::Way,
          member.ref,
          ordinal,
        )
      }
      _ => member.set_ref(0L)
    }
  }
}

///|
pub fn AreaManager::prepare_for_lookup(self : AreaManager) -> Unit {
  self.registered_closed_ways.sort()
  self.relations_manager.prepare_for_lookup()
}

///|
pub fn AreaManager::is_registered_closed_way(
  self : AreaManager,
  way_id : Int64,
) -> Bool {
  self.registered_closed_ways.binary_search(way_id) is Ok(_)
}

///|
pub fn AreaManager::get_relations_for_node(
  self : AreaManager,
  node : @osmium.Node,
) -> Array[Int64] {
  match self.m_node_relation.get(node.id) {
    Some(relation_id) => [relation_id]
    None => []
  }
}

///|
pub fn AreaManager::get_relations_for_way(
  self : AreaManager,
  way : @osmium.Way,
) -> Array[Int64] {
  match self.m_way_relation.get(way.id) {
    Some(relation_id) => [relation_id]
    None => []
  }
}

///|
pub fn AreaManager::after_way(
  self : AreaManager,
  way : @osmium.Way,
) -> Unit raise @osmium.InvalidLocation {
  self.seen_ways[way.id] = way
  if self.is_registered_closed_way(way.id) {
    for node in way.nodes {
      if !self.node_ids.contains(node.ref) {
        self.node_ids.push(node.ref)
      }
    }
    let assembler = @osmium.Assembler::new(self.assembler_config)
    ignore(assembler.assemble_way(way, self.output))
  }
}

///|
pub fn AreaManager::complete_relation(
  self : AreaManager,
  relation : @osmium.Relation,
) -> Unit {
  let ways : Array[@osmium.Way] = []
  for relation_member in relation.members {
    if relation_member.ref != 0L {
      match self.seen_ways.get(relation_member.ref) {
        Some(way) => {
          ways.push(way)
          for node in way.nodes {
            if !self.node_ids.contains(node.ref) {
              self.node_ids.push(node.ref)
            }
          }
        }
        None => ()
      }
    }
  }
  let assembler = @osmium.Assembler::new(self.assembler_config)
  ignore(assembler.assemble_relation(relation, ways, self.output)) catch {
    _ => ()
  }
}

///|
pub fn AreaManager::is_enabled(self : AreaManager) -> Bool {
  self.enabled
}

///|
pub fn AreaManager::buffer(self : AreaManager) -> @osmium.Buffer {
  self.output
}
