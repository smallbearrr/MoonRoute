// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/algorithm.hpp

///|
#derive(Eq, Debug)
pub enum Algorithm {
  CH
  MLD
}

///|
pub fn algorithms() -> Array[Algorithm] {
  [CH, MLD]
}

///|
pub fn name(algorithm : Algorithm) -> String {
  match algorithm {
    CH => "CH"
    MLD => "MLD"
  }
}

///|
pub fn identifier(algorithm : Algorithm) -> String {
  match algorithm {
    CH => "ch"
    MLD => "mld"
  }
}

///|
pub fn is_routing_algorithm(_algorithm : Algorithm) -> Bool {
  true
}

///|
pub fn has_alternative_path_search(_algorithm : Algorithm) -> Bool {
  true
}

///|
pub fn has_shortest_path_search(_algorithm : Algorithm) -> Bool {
  true
}

///|
pub fn has_direct_shortest_path_search(_algorithm : Algorithm) -> Bool {
  true
}

///|
pub fn has_map_matching(_algorithm : Algorithm) -> Bool {
  true
}

///|
pub fn has_many_to_many_search(_algorithm : Algorithm) -> Bool {
  true
}

///|
pub fn supports_distance_annotation_type(algorithm : Algorithm) -> Bool {
  match algorithm {
    CH => true
    MLD => false
  }
}

///|
pub fn has_get_tile_turns(_algorithm : Algorithm) -> Bool {
  true
}

///|
pub fn has_exclude_flags(_algorithm : Algorithm) -> Bool {
  true
}
