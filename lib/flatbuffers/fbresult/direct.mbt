// MoonRoute infrastructure, no OSRM source.

///|
fn position_bytes(value : Position) -> Bytes {
  let result : Array[Byte] = []
  for byte in value.longitude.to_le_bytes() {
    result.push(byte)
  }
  for byte in value.latitude.to_le_bytes() {
    result.push(byte)
  }
  Bytes::from_array(result[:])
}

///|
fn pair_bytes(value : Uint64Pair) -> Bytes {
  let result : Array[Byte] = []
  for word in [value.first, value.second] {
    for index in 0..<8 {
      result.push((word >> (index * 8)).to_byte())
    }
  }
  Bytes::from_array(result[:])
}

///|
pub fn create_position_vector(
  builder : @flatbuffers.Builder,
  values : Array[Position],
) -> @flatbuffers.Offset {
  builder.create_vector_structs(values.length(), 8, 4, (index, target, offset) => {
    let bytes = position_bytes(values[index])
    for i in 0..<8 {
      target[offset + i] = bytes[i]
    }
  })
}

///|
pub fn create_error_direct(
  builder : @flatbuffers.Builder,
  code : String,
  message : String,
) -> @flatbuffers.Offset {
  let code_offset = builder.create_string(code)
  let message_offset = builder.create_string(message)
  builder.start_table()
  builder.add_offset(0, code_offset)
  builder.add_offset(1, message_offset)
  builder.end_table()
}

///|
pub fn create_metadata_direct(
  builder : @flatbuffers.Builder,
  values : Array[String],
) -> @flatbuffers.Offset {
  let offsets = values.map(value => builder.create_string(value))
  let names = builder.create_vector_offsets(offsets)
  builder.start_table()
  builder.add_offset(0, names)
  builder.end_table()
}

///|
fn turn_byte(value : Turn) -> Byte {
  match value {
    None => 0
    UTurn => 1
    SharpRight => 2
    Right => 3
    SlightRight => 4
    Straight => 5
    SlightLeft => 6
    Left => 7
    SharpLeft => 8
  }
}

///|
fn maneuver_type_byte(value : ManeuverType) -> Byte {
  match value {
    Turn => 0
    NewName => 1
    Depart => 2
    Arrive => 3
    Merge => 4
    OnRamp => 5
    OffRamp => 6
    Fork => 7
    EndOfRoad => 8
    Continue => 9
    Roundabout => 10
    Rotary => 11
    RoundaboutTurn => 12
    Notification => 13
    ExitRoundabout => 14
    ExitRotary => 15
  }
}

///|
pub fn create_lane_direct(
  builder : @flatbuffers.Builder,
  values : Array[Turn],
  valid : Bool,
) -> @flatbuffers.Offset {
  let indications = builder.create_vector_u8(values.map(turn_byte))
  builder.start_table()
  builder.add_offset(0, indications)
  builder.add_bool(1, valid, false)
  builder.end_table()
}

///|
pub fn finish_fbresult(
  builder : @flatbuffers.Builder,
  root : @flatbuffers.Offset,
) -> Unit {
  builder.finish(root)
}
