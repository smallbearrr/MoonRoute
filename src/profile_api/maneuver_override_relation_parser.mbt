// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/maneuver_override_relation_parser.hpp, src/extractor/maneuver_override_relation_parser.cpp

///|
pub struct ManeuverOverrideRelationParser {}

///|
pub fn ManeuverOverrideRelationParser::new() -> ManeuverOverrideRelationParser {
  ManeuverOverrideRelationParser::{ }
}

///|
/// Parse a maneuver relation with a from way, a to way, and a via node.
/// Via ways, when present, are kept in relation member order.
pub fn ManeuverOverrideRelationParser::try_parse(
  _self : ManeuverOverrideRelationParser,
  relation : @osmium.Relation,
) -> @model.InputManeuverOverride? {
  let tags = relation.tags
  let filter = @osmium.KeyValueFilter::new(false)
  filter.add(true, "type", "maneuver")
  filter.add(true, "type", "manoeuvre")
  guard @osmium.match_any_of(tags, filter) else { return None }

  let maneuver = match tags.get_value_by_key("manoeuvre") {
    Some(value) => value
    None => tags.get_value_or("maneuver", "")
  }
  let direction = tags.get_value_or("direction", "")

  let mut from = @base.special_osm_wayid
  let mut to = @base.special_osm_wayid
  let mut via_node = @base.special_osm_nodeid
  let via_ways : Array[@base.OSMWayID] = []
  for relation_member in relation.members {
    let ref_id = relation_member.ref.reinterpret_as_uint64()
    match (relation_member.member_type, relation_member.role) {
      (@osmium.Way, "from") => {
        guard from == @base.special_osm_wayid else { return None }
        from = @base.to_alias(ref_id)
      }
      (@osmium.Way, "to") => {
        guard to == @base.special_osm_wayid else { return None }
        to = @base.to_alias(ref_id)
      }
      (@osmium.Node, "via") => {
        guard via_node == @base.special_osm_nodeid else { return None }
        via_node = @base.to_alias(ref_id)
      }
      (@osmium.Way, "via") => via_ways.push(@base.to_alias(ref_id))
      _ => ()
    }
  }
  guard from != @base.special_osm_wayid &&
    to != @base.special_osm_wayid &&
    via_node != @base.special_osm_nodeid else {
    return None
  }

  let turn_path = if via_ways.is_empty() {
    @model.AsNodePath({ from, via: via_node, to, })
  } else {
    @model.AsWayPath({ from, via: via_ways, to, })
  }
  Some({ turn_path, via_node, maneuver, direction, })
}
