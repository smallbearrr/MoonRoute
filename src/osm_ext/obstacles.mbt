// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/obstacles.hpp, src/extractor/obstacles.cpp
// Original copyright notice retained below.
// Copyright (c) 2025, Project OSRM contributors
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
// Redistributions of source code must retain the above copyright notice, this list
// of conditions and the following disclaimer.
// Redistributions in binary form must reproduce the above copyright notice, this
// list of conditions and the following disclaimer in the documentation and/or
// other materials provided with the distribution.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
// ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
// ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//

///|
#derive(Eq, Compare, Debug)
pub(all) enum Type {
  None
  Barrier
  TrafficSignals
  Stop
  GiveWay
  Crossing
  TrafficCalming
  MiniRoundabout
  TurningLoop
  TurningCircle
  StopMinor
  Gate
  Turning
  Incompressible
  All
  Combined(UInt16)
}

///|
fn Type::mask(self : Type) -> UInt16 {
  match self {
    None => 0x0000
    Barrier => 0x0001
    TrafficSignals => 0x0002
    Stop => 0x0004
    GiveWay => 0x0008
    Crossing => 0x0010
    TrafficCalming => 0x0020
    MiniRoundabout => 0x0040
    TurningLoop => 0x0080
    TurningCircle => 0x0100
    StopMinor => 0x0200
    Gate => 0x0400
    Turning => 0x01C0
    Incompressible => 0x01C1
    All => 0xFFFF
    Combined(bits) => bits
  }
}

///|
pub fn Type::or(self : Type, other : Type) -> Type {
  Combined(self.mask() | other.mask())
}

///|
pub impl BitOr for Type with fn lor(self, other) {
  self.or(other)
}

///|
#derive(Eq, Compare, Debug)
pub(all) enum Direction {
  None
  Forward
  Backward
  Both
}

///|
pub let enum_type_initializer_list : Array[(String, Type)] = [
  ("none", Type::None),
  ("barrier", Type::Barrier),
  ("traffic_signals", Type::TrafficSignals),
  ("stop", Type::Stop),
  ("stop_minor", Type::StopMinor),
  ("give_way", Type::GiveWay),
  ("crossing", Type::Crossing),
  ("traffic_calming", Type::TrafficCalming),
  ("mini_roundabout", Type::MiniRoundabout),
  ("turning_loop", Type::TurningLoop),
  ("turning_circle", Type::TurningCircle),
  ("gate", Type::Gate),
]

///|
pub let enum_direction_initializer_list : Array[(String, Direction)] = [
  ("none", Direction::None),
  ("forward", Direction::Forward),
  ("backward", Direction::Backward),
  ("both", Direction::Both),
]

///|
pub(all) struct Obstacle {
  kind : Type
  direction : Direction
  duration : Float
  weight : Float
}

///|
pub fn Obstacle::new(
  kind : Type,
  direction~ : Direction = Direction::None,
  duration~ : Float = 0.0,
  weight~ : Float = 0.0,
) -> Obstacle {
  { kind, direction, duration, weight, }
}

///|
pub fn Obstacle::get_type(self : Obstacle) -> Type {
  self.kind
}

///|
struct InternalObstacle {
  to : @base.NodeID
  mut from : @base.NodeID
  obstacle : Obstacle
}

///|
struct OsmObstacle {
  from : @base.OSMNodeID
  to : @base.OSMNodeID
  obstacle : Obstacle
}

///|
pub struct ObstacleMap {
  osm_obstacles : Array[OsmObstacle]
  mut obstacles : Array[InternalObstacle]
  mut sorted : Bool
}

///|
pub fn ObstacleMap::new() -> ObstacleMap {
  { osm_obstacles: [], obstacles: [], sorted: false, }
}

///|
pub fn ObstacleMap::emplace_osm(
  self : ObstacleMap,
  osm_node_id : @base.OSMNodeID,
  obstacle : Obstacle,
) -> Unit {
  self.osm_obstacles.push({
    from: @base.special_osm_nodeid,
    to: osm_node_id,
    obstacle,
  })
}

///|
pub fn ObstacleMap::emplace(
  self : ObstacleMap,
  from : @base.NodeID,
  to : @base.NodeID,
  obstacle : Obstacle,
) -> Unit {
  self.obstacles.push({ to, from, obstacle, })
  self.sorted = false
}

///|
#valtype
priv struct ObstacleRange {
  begin : Int32
  end : Int32
}

///|
fn ObstacleMap::find_range(
  self : ObstacleMap,
  to : @base.NodeID,
) -> ObstacleRange raise @base.Exception {
  if !self.sorted {
    raise @base.exception(
      "ObstacleMap: obstacles not sorted; call sort() before querying",
    )
  }
  let lower = match
    self.obstacles.binary_search_by(entry => entry.to.compare(to)) {
    Ok(index) => {
      let mut first = index
      while first > 0 && self.obstacles[first - 1].to == to {
        first -= 1
      }
      first
    }
    Err(index) => index
  }
  let mut upper = lower
  while upper < self.obstacles.length() && self.obstacles[upper].to == to {
    upper += 1
  }
  { begin: lower, end: upper, }
}

///|
pub fn ObstacleMap::get(
  self : ObstacleMap,
  from : @base.NodeID,
  to : @base.NodeID,
  type_filter~ : Type = Type::All,
) -> Array[Obstacle] raise @base.Exception {
  let range = self.find_range(to)
  let result : Array[Obstacle] = []
  for index in range.begin..<range.end {
    let entry = self.obstacles[index]
    if (
        from == @base.SPECIAL_NODEID ||
        entry.from == @base.SPECIAL_NODEID ||
        entry.from == from
      ) &&
      (Type::mask(entry.obstacle.kind) & Type::mask(type_filter)) != 0 {
      result.push(entry.obstacle)
    }
  }
  result
}

///|
pub fn ObstacleMap::get_all(
  self : ObstacleMap,
  to : @base.NodeID,
) -> Array[Obstacle] raise @base.Exception {
  self.get(@base.SPECIAL_NODEID, to, type_filter=Type::All)
}

///|
pub fn ObstacleMap::any(
  self : ObstacleMap,
  to : @base.NodeID,
) -> Bool raise @base.Exception {
  let range = self.find_range(to)
  range.begin != range.end
}

///|
pub fn ObstacleMap::any_for(
  self : ObstacleMap,
  from : @base.NodeID,
  to : @base.NodeID,
  type_filter~ : Type = Type::All,
) -> Bool raise @base.Exception {
  !self.get(from, to, type_filter~).is_empty()
}

///|
pub fn ObstacleMap::preProcess(
  self : ObstacleMap,
  node_ids : ArrayView[@base.OSMNodeID],
  way_node_offsets : ArrayView[Int32],
) -> Unit {
  let directional_nodes : Set[@base.OSMNodeID] = Set([])
  for entry in self.osm_obstacles {
    if entry.obstacle.direction == Forward ||
      entry.obstacle.direction == Backward {
      directional_nodes.insert(entry.to)
    }
  }
  if directional_nodes.is_empty() {
    return
  }

  let ways_by_node : Map[@base.OSMNodeID, Array[Int32]] = Map([])
  for way_index in 0..<(way_node_offsets.length() - 1) {
    let start = way_node_offsets[way_index]
    let end = way_node_offsets[way_index + 1]
    for index in start..<end {
      let node_id = node_ids[index]
      if directional_nodes.contains(node_id) {
        // Preserve traversal order and one entry per node occurrence.
        match ways_by_node.get(node_id) {
          Some(ways) => ways.push(way_index)
          None => ways_by_node[node_id] = [way_index]
        }
      }
    }
  }

  let new_entries : Array[OsmObstacle] = []
  for entry in self.osm_obstacles {
    let forward = match entry.obstacle.direction {
      Forward => true
      Backward => false
      _ => continue
    }
    guard ways_by_node.get(entry.to) is Some(ways) else { continue }
    for way_index in ways {
      let start = way_node_offsets[way_index]
      let end = way_node_offsets[way_index + 1]
      let search_start = if forward { start + 1 } else { start }
      let search_end = if forward { end } else { end - 1 }
      let mut index = search_start
      while index < search_end && node_ids[index] != entry.to {
        index += 1
      }
      let neighbor = if forward { index - 1 } else { index + 1 }
      if index < search_end && neighbor >= start && neighbor < end {
        new_entries.push({
          from: @base.to_alias(node_ids[neighbor].value()),
          to: entry.to,
          obstacle: entry.obstacle,
        })
      }
    }
  }
  for entry in new_entries {
    self.osm_obstacles.push(entry)
  }
}

///|
pub fn ObstacleMap::fixupNodes(
  self : ObstacleMap,
  node_ids : ArrayView[@base.OSMNodeID],
) -> Unit {
  let used : Array[@base.OSMNodeID] = []
  for entry in self.osm_obstacles {
    let directional = entry.obstacle.direction == Direction::Forward ||
      entry.obstacle.direction == Direction::Backward
    if !(directional && entry.from == @base.special_osm_nodeid) {
      if entry.from != @base.special_osm_nodeid {
        used.push(entry.from)
      }
      if entry.to != @base.special_osm_nodeid {
        used.push(entry.to)
      }
    }
  }
  used.sort()
  used.dedup()

  let mut node_index = 0
  let mut used_index = 0
  let internal : Array[@base.NodeID] = Array::make(
    used.length(),
    @base.SPECIAL_NODEID,
  )
  while node_index < node_ids.length() && used_index < used.length() {
    if node_ids[node_index] < used[used_index] {
      node_index += 1
    } else if used[used_index] < node_ids[node_index] {
      used_index += 1
    } else {
      internal[used_index] = node_index.reinterpret_as_uint()
      used_index += 1
    }
  }

  let converted = self.obstacles.copy()
  for entry in self.osm_obstacles {
    let directional = entry.obstacle.direction == Direction::Forward ||
      entry.obstacle.direction == Direction::Backward
    if !(directional && entry.from == @base.special_osm_nodeid) {
      let from = if entry.from == @base.special_osm_nodeid {
        @base.SPECIAL_NODEID
      } else {
        match used.binary_search(entry.from) {
          Ok(index) => internal[index]
          Err(_) => @base.SPECIAL_NODEID
        }
      }
      let to = if entry.to == @base.special_osm_nodeid {
        @base.SPECIAL_NODEID
      } else {
        match used.binary_search(entry.to) {
          Ok(index) => internal[index]
          Err(_) => @base.SPECIAL_NODEID
        }
      }
      let converted_entry : InternalObstacle = {
        to,
        from,
        obstacle: entry.obstacle,
      }
      converted.push(converted_entry)
    }
  }
  self.osm_obstacles.clear()
  self.obstacles = converted
  self.sort()
}

///|
pub fn ObstacleMap::sort(self : ObstacleMap) -> Unit {
  self.obstacles.sort_by((left, right) => left.to.compare(right.to))
  self.sorted = true
}

///|
pub fn ObstacleMap::compress(
  self : ObstacleMap,
  from : @base.NodeID,
  delendus : @base.NodeID,
  to : @base.NodeID,
) -> Unit raise @base.Exception {
  for (target, replacement) in [(to, from), (from, to)] {
    let range = self.find_range(target)
    for index in range.begin..<range.end {
      if self.obstacles[index].from == delendus {
        self.obstacles[index].from = replacement
      }
    }
  }
}
