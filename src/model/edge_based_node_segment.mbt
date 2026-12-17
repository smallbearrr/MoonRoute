// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/edge_based_node_segment.hpp

///|
#valtype
pub(all) struct EdgeBasedNodeSegment {
  forward_segment_id : @base.SegmentID
  reverse_segment_id : @base.SegmentID
  u : UInt32
  v : UInt32
  fwd_segment_position : UInt16
  is_startpoint : Bool
}

///|
pub fn EdgeBasedNodeSegment::new() -> EdgeBasedNodeSegment {
  {
    forward_segment_id: @base.SegmentID::new(@base.SPECIAL_SEGMENTID, false),
    reverse_segment_id: @base.SegmentID::new(@base.SPECIAL_SEGMENTID, false),
    u: @base.SPECIAL_NODEID,
    v: @base.SPECIAL_NODEID,
    fwd_segment_position: (0x7fff).to_uint16(),
    is_startpoint: false,
  }
}

///|
pub fn EdgeBasedNodeSegment::with_values(
  forward_segment_id : @base.SegmentID,
  reverse_segment_id : @base.SegmentID,
  u : UInt32,
  v : UInt32,
  fwd_segment_position : UInt16,
  is_startpoint : Bool,
) -> EdgeBasedNodeSegment {
  if !forward_segment_id.enabled && !reverse_segment_id.enabled {
    abort("at least one segment direction must be enabled")
  }
  {
    forward_segment_id,
    reverse_segment_id,
    u,
    v,
    fwd_segment_position: fwd_segment_position & (0x7fff).to_uint16(),
    is_startpoint,
  }
}
