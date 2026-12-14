// MoonRoute infrastructure, no OSRM source.

///|
priv struct QueryNodeData {
  nodes : Bytes
  annotations : Bytes
}

///|
fn QueryNodeData::load(index : @io.SharedDataIndex) -> QueryNodeData raise {
  let name = "/common/ebg_node_data"
  {
    nodes: read_query_block(index, name + "/nodes", 12UL),
    annotations: read_query_block(index, name + "/annotations", 8UL),
  }
}

///|
fn QueryNodeData::node_word(
  self : Self,
  node : UInt32,
  field : Int32,
) -> UInt32 {
  guard node < (self.nodes.length() / 12).reinterpret_as_uint() else {
    abort("edge-based node out of bounds")
  }
  self.nodes.unsafe_read_uint32_le(node.reinterpret_as_int() * 12 + field)
}

///|
fn QueryNodeData::annotation_offset(self : Self, node : UInt32) -> Int32 {
  let annotation = self.node_word(node, 8) & 0x7fffffffU
  guard annotation < (self.annotations.length() / 8).reinterpret_as_uint() else {
    abort("edge-based annotation out of bounds")
  }
  annotation.reinterpret_as_int() * 8
}

///|
fn QueryNodeData::geometry(self : Self, node : UInt32) -> @base.GeometryID {
  let packed = self.node_word(node, 0)
  @base.GeometryID::new(packed & 0x7fffffffU, packed >> 31 != 0U)
}

///|
fn QueryNodeData::component(self : Self, node : UInt32) -> @base.ComponentID {
  let packed = self.node_word(node, 4)
  { id: packed & 0x7fffffffU, is_tiny: packed >> 31 != 0U, }
}

///|
fn QueryNodeData::classes(self : Self, node : UInt32) -> Byte {
  self.annotations[self.annotation_offset(node) + 6]
}

///|
priv struct QueryTurnData {
  instructions : Bytes
  lane_data_ids : Bytes
  entry_class_ids : Bytes
  pre_bearings : Bytes
  post_bearings : Bytes
}

///|
fn QueryTurnData::load(index : @io.SharedDataIndex) -> QueryTurnData raise {
  let name = "/common/turn_data"
  {
    instructions: read_query_block(index, name + "/turn_instructions", 1UL),
    lane_data_ids: read_query_block(index, name + "/lane_data_ids", 2UL),
    entry_class_ids: read_query_block(index, name + "/entry_class_ids", 2UL),
    pre_bearings: read_query_block(index, name + "/pre_turn_bearings", 1UL),
    post_bearings: read_query_block(index, name + "/post_turn_bearings", 1UL),
  }
}

///|
fn read_query_halfword(bytes : Bytes, index : UInt32) -> UInt16 {
  guard index < (bytes.length() / 2).reinterpret_as_uint() else {
    abort("data index out of bounds")
  }
  bytes.unsafe_read_uint16_le(index.reinterpret_as_int() * 2)
}

///|
fn QueryTurnData::instruction(
  self : Self,
  edge : UInt32,
) -> @model.TurnInstruction {
  let bits = self.instructions[edge.reinterpret_as_int()].to_int()
  @model.TurnInstruction::new((bits & 0x1f).to_byte(), (bits >> 5).to_byte())
}

///|
fn read_query_bearing(bytes : Bytes, edge : UInt32) -> @model.TurnBearing {
  let offset = edge.reinterpret_as_int()
  // A single complete record satisfies the decoder's width check.
  try! @io.Bytewise::from_bytes(bytes[offset:offset + 1])
}

///|
fn read_query_entry_class(bytes : Bytes, id : UInt16) -> @model.EntryClass {
  let offset = id.to_int() * 8
  try! @io.Bytewise::from_bytes(bytes[offset:offset + 8])
}
