// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/scripting_environment.hpp

///|
/// Keep the input buffer alive alongside the extracted objects and relations.
pub(all) struct ScriptingResults {
  mut osmium_buffer : @osmium.Buffer?
  mut resulting_nodes : Array[(@osmium.Node, ExtractionNode)]
  mut resulting_ways : Array[(@osmium.Way, ExtractionWay)]
  mut resulting_restrictions : Array[@model.InputTurnRestriction]
  mut resulting_maneuver_overrides : Array[@model.InputManeuverOverride]
}

///|
pub fn ScriptingResults::new(
  osmium_buffer? : @osmium.Buffer,
) -> ScriptingResults {
  {
    osmium_buffer,
    resulting_nodes: [],
    resulting_ways: [],
    resulting_restrictions: [],
    resulting_maneuver_overrides: [],
  }
}

///|
/// Shared state owned by a concrete scripting environment.
pub struct ScriptingEnvironmentState {
  pub relations_stash : @osm_ext.ExtractionRelationContainer
  pub obstacle_map : @osm_ext.ObstacleMap
  pub area_manager : @area_core.AreaManager
}

///|
pub fn ScriptingEnvironmentState::new() -> ScriptingEnvironmentState {
  let relations_stash = @osm_ext.ExtractionRelationContainer::new()
  {
    relations_stash,
    obstacle_map: @osm_ext.ObstacleMap::new(),
    area_manager: @area_core.AreaManager::new(relations_stash),
  }
}

///|
/// Processes OSM objects by applying profile callbacks.
pub(open) trait ScriptingEnvironment {
  fn state(Self) -> ScriptingEnvironmentState
  fn get_profile_properties(Self) -> @model.ProfileProperties raise
  fn get_excludable_classes(Self) -> Array[Array[String]] raise
  fn get_class_names(Self) -> Array[String] raise
  fn get_name_suffix_list(Self) -> Array[String] raise
  fn get_restrictions(Self) -> Array[String] raise
  fn get_relations(Self) -> Array[String] raise
  fn process_turn(Self, ExtractionTurn) -> Unit raise
  /// True when turn results depend only on the input turn and read-only state.
  fn turn_processing_is_pure(Self) -> Bool = _
  fn process_segment(Self, ExtractionSegment) -> Unit raise
  fn process_relation(Self, ScriptingResults) -> Unit raise
  fn process_elements(
    Self,
    ScriptingResults,
    RestrictionParser,
    ManeuverOverrideRelationParser,
  ) -> Unit raise
  fn has_location_dependent_data(Self) -> Bool
  fn needs_way_locations(Self) -> Bool
  fn observes_nodes_for_driving_side(Self) -> Bool
  fn observe_nodes_for_driving_side(Self, @osmium.Buffer) -> Unit
}

///|
impl ScriptingEnvironment with fn turn_processing_is_pure(_) {
  false
}
