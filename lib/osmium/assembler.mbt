// MoonRoute infrastructure, no OSRM source.

///|
pub(all) struct AssemblerConfig {
  mut debug_level : Int32
  mut ignore_invalid_locations : Bool
  mut create_empty_areas : Bool
  mut keep_type_tag : Bool
}

///|
pub fn AssemblerConfig::new() -> AssemblerConfig {
  AssemblerConfig::{
    debug_level: 0,
    ignore_invalid_locations: false,
    create_empty_areas: true,
    keep_type_tag: false,
  }
}

///|
pub struct Assembler {
  priv config : AssemblerConfig
}

///|
pub fn Assembler::new(config : AssemblerConfig) -> Assembler {
  Assembler::{ config, }
}

///|
fn copy_way_nodes(
  way : Way,
  ignore_invalid : Bool,
) -> Array[NodeRef] raise InvalidLocation {
  let nodes : Array[NodeRef] = []
  for node in way.nodes {
    if !node.location.valid() {
      if !ignore_invalid {
        raise InvalidLocation::InvalidLocation("invalid location in path")
      }
    } else if nodes.is_empty() ||
      nodes[nodes.length() - 1].location != node.location {
      nodes.push(NodeRef::{ ref: node.ref, location: node.location, })
    }
  }
  nodes
}

///|
fn signed_area(nodes : Array[NodeRef]) -> Int64 {
  let mut sum = 0L
  for i in 0..<(nodes.length() - 1) {
    let a = nodes[i].location
    let b = nodes[i + 1].location
    sum += a.x.to_int64() * b.y.to_int64() - b.x.to_int64() * a.y.to_int64()
  }
  sum
}

///|
fn reverse_closed_ring(nodes : Array[NodeRef]) -> Array[NodeRef] {
  let result = []
  let mut i = nodes.length() - 2
  while i >= 0 {
    result.push(nodes[i])
    i -= 1
  }
  if !result.is_empty() {
    result.push(result[0])
  }
  result
}

///|
fn normalize_ring(
  nodes : Array[NodeRef],
  counterclockwise : Bool,
) -> Array[NodeRef] {
  let area = signed_area(nodes)
  if (area > 0L) == counterclockwise {
    nodes
  } else {
    reverse_closed_ring(nodes)
  }
}

///|
pub fn Assembler::assemble_way(
  self : Assembler,
  way : Way,
  output : Buffer,
) -> Bool raise InvalidLocation {
  if !way.ends_have_same_id() {
    return false
  }
  let nodes = copy_way_nodes(way, self.config.ignore_invalid_locations)
  if nodes.length() < 4 ||
    nodes[0].location != nodes[nodes.length() - 1].location {
    return false
  }
  let ring = AreaRing::{ outer: normalize_ring(nodes, true), inners: [], }
  ignore(
    output.add_area(id=way.id * 2L, rings=[ring], tags=tag_pairs(way.tags)),
  )
  true
}

///|
fn tag_pairs(
  tags : TagList,
  skip_type~ : Bool = false,
) -> Array[(String, String)] {
  let result = []
  for tag in tags.iter() {
    if !skip_type || tag.key != "type" {
      result.push((tag.key, tag.value))
    }
  }
  result
}

///|
priv struct Segment {
  a : NodeRef
  b : NodeRef
}

///|
priv struct BuiltRing {
  nodes : Array[NodeRef]
  role : Bool
  area : Int64
  mut depth : Int32
  mut parent : Int32
}

///|
fn cross(a : Location, b : Location, c : Location) -> Int64 {
  let ab_x = b.x.to_int64() - a.x.to_int64()
  let ab_y = b.y.to_int64() - a.y.to_int64()
  let ac_x = c.x.to_int64() - a.x.to_int64()
  let ac_y = c.y.to_int64() - a.y.to_int64()
  ab_x * ac_y - ab_y * ac_x
}

///|
fn segment_bounds(a : Location, b : Location) -> (Location, Location) {
  if a < b {
    (a, b)
  } else {
    (b, a)
  }
}

///|
fn segments_intersect_beyond_endpoints(
  a : Location,
  b : Location,
  c : Location,
  d : Location,
) -> Bool {
  let ab_c = cross(a, b, c)
  let ab_d = cross(a, b, d)
  let (ab_start, ab_end) = segment_bounds(a, b)
  let (cd_start, cd_end) = segment_bounds(c, d)
  // Lexicographic order follows the line for collinear points, including vertical edges.
  if ab_c == 0L && ab_d == 0L {
    return ab_start < cd_end && cd_start < ab_end
  }
  let cd_a = cross(c, d, a)
  let cd_b = cross(c, d, b)
  (ab_c == 0L && ab_start < c && c < ab_end) ||
  (ab_d == 0L && ab_start < d && d < ab_end) ||
  (cd_a == 0L && cd_start < a && a < cd_end) ||
  (cd_b == 0L && cd_start < b && b < cd_end) ||
  (
    ab_c != 0L &&
    ab_d != 0L &&
    cd_a != 0L &&
    cd_b != 0L &&
    (ab_c < 0L) != (ab_d < 0L) &&
    (cd_a < 0L) != (cd_b < 0L)
  )
}

///|
fn point_inside(point : Location, ring : Array[NodeRef]) -> Bool {
  let mut inside = false
  for i in 0..<(ring.length() - 1) {
    let a = ring[i].location
    let b = ring[i + 1].location
    if (a.y > point.y) != (b.y > point.y) {
      let lhs = (point.x - a.x).to_int64() * (b.y - a.y).to_int64()
      let rhs = (b.x - a.x).to_int64() * (point.y - a.y).to_int64()
      if (b.y > a.y && lhs < rhs) || (b.y < a.y && lhs > rhs) {
        inside = !inside
      }
    }
  }
  inside
}

///|
fn ring_min_point(nodes : Array[NodeRef]) -> Location {
  let mut point = nodes[0].location
  for node in nodes {
    if node.location.x < point.x ||
      (node.location.x == point.x && node.location.y < point.y) {
      point = node.location
    }
  }
  point
}

///|
fn ring_self_intersects(nodes : Array[NodeRef]) -> Bool {
  let segment_count = nodes.length() - 1
  for i in 0..<segment_count {
    let a = nodes[i].location
    let b = nodes[i + 1].location
    for j in (i + 1)..<segment_count {
      let c = nodes[j].location
      let d = nodes[j + 1].location
      if segments_intersect_beyond_endpoints(a, b, c, d) {
        return true
      }
    }
  }
  false
}

///|
fn join_segments(segments : Array[Segment], role : Bool) -> Array[BuiltRing]? {
  let rings : Array[BuiltRing] = []
  let used = Array::make(segments.length(), false)
  for start_index in 0..<segments.length() {
    if used[start_index] {
      continue
    }
    let nodes : Array[NodeRef] = [
      segments[start_index].a,
      segments[start_index].b,
    ]
    used[start_index] = true
    let start = nodes[0].location
    let mut closed = nodes[1].location == start
    while !closed {
      let endpoint = nodes[nodes.length() - 1].location
      let mut found = -1
      let mut reverse = false
      for candidate in 0..<segments.length() {
        if !used[candidate] {
          if segments[candidate].a.location == endpoint {
            found = candidate
            reverse = false
            break
          }
          if segments[candidate].b.location == endpoint {
            found = candidate
            reverse = true
            break
          }
        }
      }
      if found < 0 {
        return None
      }
      used[found] = true
      if reverse {
        nodes.push(segments[found].a)
      } else {
        nodes.push(segments[found].b)
      }
      closed = nodes[nodes.length() - 1].location == start
      if nodes.length() > segments.length() + 1 {
        return None
      }
    }
    if nodes.length() < 4 || signed_area(nodes) == 0L {
      return None
    }
    rings.push(BuiltRing::{
      nodes,
      role,
      area: signed_area(nodes),
      depth: 0,
      parent: -1,
    })
  }
  Some(rings)
}

///|
fn relation_rings(
  ways : Array[Way],
  relation : Relation,
  ignore_invalid : Bool,
) -> Array[BuiltRing]? raise InvalidLocation {
  let outer : Array[Segment] = []
  let inner : Array[Segment] = []
  for way in ways {
    let nodes = copy_way_nodes(way, ignore_invalid)
    if nodes.length() < 2 {
      continue
    }
    let role = relation_role(relation, way.id)
    if role is None {
      continue
    }
    for i in 0..<(nodes.length() - 1) {
      let a = nodes[i]
      let b = nodes[i + 1]
      if a.location != b.location {
        let segments = if role.unwrap() { outer } else { inner }
        let mut duplicate = -1
        let mut same_direction = false
        for j in 0..<segments.length() {
          if segments[j].a.location == a.location &&
            segments[j].b.location == b.location {
            duplicate = j
            same_direction = true
            break
          }
          if segments[j].a.location == b.location &&
            segments[j].b.location == a.location {
            duplicate = j
            same_direction = false
            break
          }
        }
        if duplicate >= 0 {
          if same_direction {
            return None
          }
          ignore(segments.remove(duplicate))
        } else {
          segments.push(Segment::{ a, b, })
        }
      }
    }
  }
  let result : Array[BuiltRing] = []
  match join_segments(outer, true) {
    Some(rings) =>
      for ring in rings {
        result.push(ring)
      }
    None => return None
  }
  match join_segments(inner, false) {
    Some(rings) =>
      for ring in rings {
        result.push(ring)
      }
    None => return None
  }
  for i in 0..<result.length() {
    if ring_self_intersects(result[i].nodes) {
      return None
    }
    for j in (i + 1)..<result.length() {
      let a = result[i].nodes
      let b = result[j].nodes
      for ai in 0..<(a.length() - 1) {
        for bi in 0..<(b.length() - 1) {
          let p = a[ai].location
          let q = a[ai + 1].location
          let r = b[bi].location
          let s = b[bi + 1].location
          if segments_intersect_beyond_endpoints(p, q, r, s) {
            return None
          }
        }
      }
    }
  }
  for i in 0..<result.length() {
    let point = result[i].nodes[0].location
    let mut parent = -1
    let mut parent_area = 0L
    for j in 0..<result.length() {
      if i != j && point_inside(point, result[j].nodes) {
        let area = if result[j].area < 0L {
          0L - result[j].area
        } else {
          result[j].area
        }
        if parent < 0 || area < parent_area {
          parent = j
          parent_area = area
        }
      }
    }
    result[i].parent = parent
  }
  for i in 0..<result.length() {
    let mut depth = 0
    let mut parent = result[i].parent
    while parent >= 0 {
      depth += 1
      parent = result[parent].parent
      if depth > result.length() {
        return None
      }
    }
    result[i].depth = depth
    let should_outer = depth % 2 == 0
    if result[i].role != should_outer {
      return None
    }
  }
  Some(result)
}

///|
fn relation_role(relation : Relation, way_id : Int64) -> Bool? {
  for member in relation.members {
    if member.member_type is ItemType::Way && member.ref == way_id {
      if member.role == "outer" || member.role == "" {
        return Some(true)
      }
      if member.role == "inner" {
        return Some(false)
      }
    }
  }
  None
}

///|
pub fn Assembler::assemble_relation(
  self : Assembler,
  relation : Relation,
  ways : Array[Way],
  output : Buffer,
) -> Bool raise InvalidLocation {
  match relation_rings(ways, relation, self.config.ignore_invalid_locations) {
    None => {
      if self.config.create_empty_areas {
        ignore(
          output.add_area(
            id=relation.id * 2L + 1L,
            rings=[],
            tags=tag_pairs(relation.tags, skip_type=!self.config.keep_type_tag),
          ),
        )
      }
      false
    }
    Some(rings) => {
      let mut has_outer = false
      for ring in rings {
        if ring.depth % 2 == 0 {
          has_outer = true
        }
      }
      if !has_outer {
        if self.config.create_empty_areas {
          ignore(
            output.add_area(
              id=relation.id * 2L + 1L,
              rings=[],
              tags=tag_pairs(
                relation.tags,
                skip_type=!self.config.keep_type_tag,
              ),
            ),
          )
        }
        return false
      }
      let outers : Array[Int32] = []
      for i in 0..<rings.length() {
        if rings[i].depth % 2 == 0 {
          outers.push(i)
        }
      }
      for i in 1..<outers.length() {
        let value = outers[i]
        let value_point = ring_min_point(rings[value].nodes)
        let mut j = i
        while j > 0 {
          let previous = outers[j - 1]
          let previous_point = ring_min_point(rings[previous].nodes)
          if previous_point.x < value_point.x ||
            (
              previous_point.x == value_point.x &&
              previous_point.y <= value_point.y
            ) {
            break
          }
          outers[j] = previous
          j -= 1
        }
        outers[j] = value
      }
      let area_rings : Array[AreaRing] = []
      for outer_index in outers {
        let outer_nodes = normalize_ring(rings[outer_index].nodes, true)
        let inners : Array[Array[NodeRef]] = []
        for inner_index in 0..<rings.length() {
          if rings[inner_index].depth % 2 == 1 {
            let mut ancestor = rings[inner_index].parent
            while ancestor >= 0 && rings[ancestor].depth % 2 == 1 {
              ancestor = rings[ancestor].parent
            }
            if ancestor == outer_index {
              inners.push(normalize_ring(rings[inner_index].nodes, false))
            }
          }
        }
        area_rings.push(AreaRing::{ outer: outer_nodes, inners, })
      }
      let rel_tags = tag_pairs(
        relation.tags,
        skip_type=!self.config.keep_type_tag,
      )
      let mut outer_member_count = 0
      for relation_member in relation.members {
        if relation_member.member_type is ItemType::Way &&
          (relation_member.role == "outer" || relation_member.role == "") {
          outer_member_count += 1
        }
      }
      let tags = if rel_tags.is_empty() &&
        outers.length() == 1 &&
        rings[outers[0]].depth == 0 &&
        outer_member_count == 1 {
        let mut path_tags : Way? = None
        for way in ways {
          if relation_role(relation, way.id) is Some(true) &&
            way.ends_have_same_id() {
            path_tags = Some(way)
            break
          }
        }
        match path_tags {
          Some(way) => tag_pairs(way.tags)
          None => rel_tags
        }
      } else {
        rel_tags
      }
      ignore(output.add_area(id=relation.id * 2L + 1L, rings=area_rings, tags~))
      true
    }
  }
}
