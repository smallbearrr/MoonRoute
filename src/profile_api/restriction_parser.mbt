// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/restriction_parser.hpp, src/extractor/restriction_parser.cpp

///|
pub struct RestrictionParser {
  use_turn_restrictions : Bool
  parse_conditionals : Bool
  restrictions : Array[String]
  filter : @osmium.KeyFilter
}

///|
pub fn RestrictionParser::new(
  use_turn_restrictions : Bool,
  parse_conditionals : Bool,
  restrictions : Array[String],
) -> RestrictionParser {
  let unique_restrictions : Array[String] = []
  for restriction in restrictions {
    if !unique_restrictions.contains(restriction) {
      unique_restrictions.push(restriction)
    }
  }
  unique_restrictions.sort()

  if use_turn_restrictions {
    let log = @base.Log::new(@base.LogInfo)
    if unique_restrictions.length() > 0 {
      log
      .write("Found \{unique_restrictions.length()} turn restriction tags:")
      .flush()
      for restriction in unique_restrictions {
        @base.Log::new(@base.LogInfo).write("  \{restriction}").flush()
      }
    } else {
      log.write("Found no turn restriction tags").flush()
    }
  }

  let filter = @osmium.KeyFilter::new(false)
  filter.add(true, "restriction")
  if parse_conditionals {
    filter.add(true, "restriction:conditional")
    for restriction in restrictions {
      filter.add(true, "restriction:\{restriction}:conditional")
    }
  }
  for restriction in restrictions {
    filter.add(true, "restriction:\{restriction}")
  }

  {
    use_turn_restrictions,
    parse_conditionals,
    restrictions: unique_restrictions,
    filter,
  }
}

///|
pub fn RestrictionParser::try_parse(
  self : RestrictionParser,
  relation : @osmium.Relation,
) -> Array[@model.InputTurnRestriction] {
  if !self.use_turn_restrictions {
    return []
  }

  let matching_tags = self.filter.filter_tags(relation.tags)
  if matching_tags.length() == 0 {
    return []
  }

  match relation.tags.get_value_by_key("except") {
    Some(except) if self.should_ignore_restriction(except) => return []
    _ => ()
  }

  let mut is_only_restriction = false
  let mut is_multi_from = false
  let mut is_multi_to = false
  let mut condition : Array[@ds.OpeningHours] = []

  for tag in matching_tags {
    let value = tag.value
    if value.has_prefix("only_") {
      is_only_restriction = true
    } else if value.has_prefix("no_") && !value.has_suffix("_on_red") {
      is_only_restriction = false
      if value.has_prefix("no_exit") {
        is_multi_to = true
      } else if value.has_prefix("no_entry") {
        is_multi_from = true
      }
    } else {
      return []
    }

    if self.parse_conditionals {
      let parsed = @ds.parse_conditional_restrictions(value)
      for parsed_value in parsed {
        let hours = @ds.parse_opening_hours(parsed_value.condition)
        if hours.length() == 0 {
          return []
        }
        condition = hours
      }
    }
  }

  let invalid_osm_id = 0xffffffffffffffffUL
  let from_ways : Array[@base.OSMWayID] = []
  let mut via_node = invalid_osm_id
  let via_ways : Array[@base.OSMWayID] = []
  let to_ways : Array[@base.OSMWayID] = []
  let mut is_node_restriction = true

  for relation_member in relation.members {
    let is_from_role = relation_member.role == "from"
    let is_to_role = relation_member.role == "to"
    let is_via_role = relation_member.role == "via"
    if !is_from_role && !is_to_role && !is_via_role {
      continue
    }

    match relation_member.member_type {
      @osmium.Node if is_from_role || is_to_role => ()
      @osmium.Node => {
        via_node = relation_member.ref.reinterpret_as_uint64()
        is_node_restriction = true
      }
      @osmium.Way => {
        let way_id = @base.to_alias(relation_member.ref.reinterpret_as_uint64())
        if is_from_role {
          from_ways.push(way_id)
        } else if is_to_role {
          to_ways.push(way_id)
        } else {
          via_ways.push(way_id)
          is_node_restriction = false
        }
      }
      _ => ()
    }
  }

  if from_ways.length() == 0 ||
    (via_node == invalid_osm_id && via_ways.length() == 0) ||
    to_ways.length() == 0 {
    return []
  }
  if from_ways.length() > 1 && !is_multi_from {
    return []
  }
  if to_ways.length() > 1 && !is_multi_to {
    return []
  }

  let parsed_restrictions : Array[@model.InputTurnRestriction] = []
  for from in from_ways {
    for to in to_ways {
      let turn_path = if is_node_restriction {
        @model.AsNodePath({ from, via: @base.to_alias(via_node), to, })
      } else {
        @model.AsWayPath({ from, via: via_ways, to, })
      }
      parsed_restrictions.push({
        turn_path,
        is_only: is_only_restriction,
        condition,
      })
    }
  }
  parsed_restrictions
}

///|
fn RestrictionParser::should_ignore_restriction(
  self : RestrictionParser,
  except_tag_string : String,
) -> Bool {
  if except_tag_string == "" {
    return false
  }
  for mode in except_tag_string.split(";") {
    let mode = mode.to_owned()
    for restriction in self.restrictions {
      if restriction == mode {
        return true
      }
    }
  }
  false
}
