// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/typedefs.hpp
// Copyright (c) 2017, Project OSRM contributors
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

///|
pub struct OsmNodeTag {}

///|
pub struct OsmWayTag {}

///|
pub struct DuplicatedNodeTag {}

///|
pub struct EdgeWeightTag {}

///|
pub struct EdgeDurationTag {}

///|
pub struct EdgeDistanceTag {}

///|
pub struct SegmentWeightTag {}

///|
pub struct SegmentDurationTag {}

///|
pub struct TurnPenaltyTag {}

///|
pub type OSMNodeID = Alias[UInt64, OsmNodeTag]

///|
pub type OSMWayID = Alias[UInt64, OsmWayTag]

///|
pub type DuplicatedNodeID = UInt64

///|
pub type RestrictionID = UInt64

///|
pub let special_osm_nodeid : OSMNodeID = to_alias(@uint64.MAX_VALUE)

///|
pub let special_osm_wayid : OSMWayID = to_alias(@uint64.MAX_VALUE)

///|
pub let max_osm_nodeid : OSMNodeID = to_alias(@uint64.MAX_VALUE)

///|
pub let min_osm_nodeid : OSMNodeID = to_alias(0UL)

///|
pub let max_osm_wayid : OSMWayID = to_alias(@uint64.MAX_VALUE)

///|
pub let min_osm_wayid : OSMWayID = to_alias(0UL)

///|
pub type NodeID = UInt32

///|
pub type EdgeID = UInt32

///|
pub type StringViewID = UInt32

///|
pub type AnnotationID = UInt32

///|
pub type PackedGeometryID = UInt32

///|
pub type EdgeWeight = Alias[Int32, EdgeWeightTag]

///|
pub type EdgeDuration = Alias[Int32, EdgeDurationTag]

///|
pub type EdgeDistance = Alias[Float, EdgeDistanceTag]

///|
pub type SegmentWeight = Alias[UInt32, SegmentWeightTag]

///|
pub type SegmentDuration = Alias[UInt32, SegmentDurationTag]

///|
pub type TurnPenalty = Alias[Int16, TurnPenaltyTag]

///|
pub const INVALID_INDEX : UInt64 = @uint64.MAX_VALUE

///|
pub type LaneID = Byte

///|
pub const INVALID_LANEID : LaneID = 255

///|
pub type LaneDataID = UInt16

///|
pub const INVALID_LANE_DATAID : LaneDataID = 65535

///|
pub type LaneDescriptionID = UInt16

///|
pub const INVALID_LANE_DESCRIPTIONID : LaneDescriptionID = 65535

///|
pub type BearingClassID = UInt32

///|
pub type DiscreteBearing = UInt16

///|
pub type EntryClassID = UInt16

///|
pub const SPECIAL_NODEID : NodeID = @uint.MAX_VALUE

///|
pub const SPECIAL_SEGMENTID : NodeID = @uint.MAX_VALUE >> 1

///|
pub const SPECIAL_GEOMETRYID : PackedGeometryID = @uint.MAX_VALUE >> 1

///|
pub const SPECIAL_EDGEID : EdgeID = @uint.MAX_VALUE

///|
pub const SPECIAL_RESTRICTIONID : RestrictionID = @uint64.MAX_VALUE

///|
pub const INVALID_STRINGVIEWID : StringViewID = @uint.MAX_VALUE

///|
pub const EMPTY_STRINGVIEWID : StringViewID = 0

///|

///|
pub const INVALID_COMPONENTID : UInt32 = 0

///|
pub const SEGMENT_WEIGHT_BITS : Int32 = 22

///|
pub const SEGMENT_DURATION_BITS : Int32 = 22

///|
pub let invalid_segment_weight : SegmentWeight = to_alias(
  (1U << SEGMENT_WEIGHT_BITS) - 1U,
)

///|
pub let invalid_segment_duration : SegmentDuration = to_alias(
  (1U << SEGMENT_DURATION_BITS) - 1U,
)

///|
pub let max_segment_weight : SegmentWeight = to_alias(
  (1U << SEGMENT_WEIGHT_BITS) - 2U,
)

///|
pub let max_segment_duration : SegmentDuration = to_alias(
  (1U << SEGMENT_DURATION_BITS) - 2U,
)

///|
pub let invalid_edge_weight : EdgeWeight = to_alias(@int.MAX_VALUE)

///|
pub let invalid_edge_duration : EdgeDuration = to_alias(@int.MAX_VALUE)

///|
pub let invalid_edge_distance : EdgeDistance = to_alias(3.4028234663852886e38)

///|
pub let invalid_turn_penalty : TurnPenalty = to_alias(@int16.MAX_VALUE)

///|
pub let invalid_fallback_speed : EdgeDistance = to_alias(3.4028234663852886e38)

///|
pub let maximal_edge_weight : EdgeWeight = invalid_edge_weight

///|
pub let maximal_edge_duration : EdgeDuration = invalid_edge_duration

///|
pub let maximal_edge_distance : EdgeDistance = invalid_edge_distance

///|
pub let maximal_turn_penalty : TurnPenalty = invalid_turn_penalty

///|
pub type DatasourceID = Byte

///|
pub type BisectionID = UInt32

///|
pub type LevelID = Byte

///|
pub type CellID = UInt32

///|
pub type PartitionID = UInt64

///|
pub const INVALID_LEVEL_ID : LevelID = 255

///|
pub const INVALID_CELL_ID : CellID = @uint.MAX_VALUE

///|
pub(all) struct SegmentID {
  id : UInt32
  enabled : Bool
}

///|
pub fn SegmentID::new(id : UInt32, enabled : Bool) -> SegmentID {
  { id, enabled, }
}

///|
pub(all) struct GeometryID {
  id : UInt32
  forward : Bool
}

///|
pub fn GeometryID::new(id : UInt32, forward : Bool) -> GeometryID {
  { id, forward, }
}

///|
pub fn GeometryID::default() -> GeometryID {
  { id: @uint.MAX_VALUE >> 1, forward: false, }
}

///|
pub(all) struct ComponentID {
  id : UInt32
  is_tiny : Bool
}
