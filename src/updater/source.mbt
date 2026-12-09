// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/updater/source.hpp

///|
#derive(Eq, Compare, Debug)
pub(all) struct Segment {
  from : UInt64
  to : UInt64
}

///|
pub fn Segment::default() -> Segment {
  { from: 0, to: 0, }
}

///|
pub fn Segment::new(from : UInt64, to : UInt64) -> Segment {
  { from, to, }
}

///|
pub fn Segment::from_osm_node_ids(
  from : @base.OSMNodeID,
  to : @base.OSMNodeID,
) -> Segment {
  { from: @base.from_alias(from), to: @base.from_alias(to), }
}

///|
#derive(Eq, Compare, Debug)
pub(all) struct Turn {
  from : UInt64
  via : UInt64
  to : UInt64
}

///|
pub fn Turn::default() -> Turn {
  { from: 0, via: 0, to: 0, }
}

///|
pub fn Turn::new(from : UInt64, via : UInt64, to : UInt64) -> Turn {
  { from, via, to, }
}

///|
pub fn Turn::from_osm_node_ids(
  from : @base.OSMNodeID,
  via : @base.OSMNodeID,
  to : @base.OSMNodeID,
) -> Turn {
  {
    from: @base.from_alias(from),
    via: @base.from_alias(via),
    to: @base.from_alias(to),
  }
}

///|
pub(all) struct SpeedSource {
  speed : Double
  rate : Double?
  source : Byte
}

///|
pub fn SpeedSource::default() -> SpeedSource {
  { speed: 0.0, rate: None, source: 0, }
}

///|
pub(all) struct PenaltySource {
  duration : Double
  weight : Double
  source : Byte
}

///|
pub fn PenaltySource::default() -> PenaltySource {
  { duration: 0.0, weight: 0.0 / 0.0, source: 0, }
}

///|
pub(all) struct LookupTable[Key, Value] {
  lookup : Array[(Key, Value)]
}

///|
pub fn[Key, Value] LookupTable::new() -> LookupTable[Key, Value] {
  { lookup: [], }
}

///|
pub fn[Key : Compare, Value] LookupTable::get(
  self : LookupTable[Key, Value],
  key : Key,
) -> Value? {
  let found = for low = 0, high = self.lookup.length(); low < high; {
    let middle = low + (high - low) / 2
    if self.lookup[middle].0 < key {
      continue middle + 1, high
    } else {
      continue low, middle
    }
  } nobreak {
    low
  }
  if found < self.lookup.length() &&
    !(self.lookup[found].0 < key) &&
    !(key < self.lookup[found].0) {
    Some(self.lookup[found].1)
  } else {
    None
  }
}

///|
pub type SegmentLookupTable = LookupTable[Segment, SpeedSource]

///|
pub type TurnLookupTable = LookupTable[Turn, PenaltySource]
