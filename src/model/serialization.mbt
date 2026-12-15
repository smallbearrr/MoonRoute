// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/serialization.hpp

///|
pub impl @io.Bytewise for TurnInstruction with fn byte_width() {
  1
}

///|
pub impl @io.Bytewise for TurnInstruction with fn to_bytes(value) {
  let type_bits = value.type_.to_int() & 0x1f
  let modifier_bits = value.direction_modifier.to_int() << 5
  Bytes::from_array([(type_bits | modifier_bits).to_byte()])
}

///|
pub impl @io.Bytewise for TurnInstruction with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 1)
  let type_bits = value.type_.to_int() & 0x1f
  let modifier_bits = value.direction_modifier.to_int() << 5
  target.write_byte((type_bits | modifier_bits).to_byte())
}

///|
pub impl @io.Bytewise for TurnInstruction with fn from_bytes(bytes) {
  if bytes.length() != 1 {
    raise @base.exception("invalid turn instruction width")
  }
  let bits = bytes[0].to_int()
  TurnInstruction::new((bits & 0x1f).to_byte(), (bits >> 5).to_byte())
}

///|
pub impl @io.Bytewise for TurnBearing with fn byte_width() {
  1
}

///|
pub impl @io.Bytewise for TurnBearing with fn to_bytes(value) {
  Bytes::from_array([value.bearing])
}

///|
pub impl @io.Bytewise for TurnBearing with fn encode(
  value,
  target,
  expected_width,
) {
  check_serialized_width(expected_width, 1)
  target.write_byte(value.bearing)
}

///|
pub impl @io.Bytewise for TurnBearing with fn from_bytes(bytes) {
  if bytes.length() != 1 {
    raise @base.exception("invalid turn bearing width")
  }
  { bearing: bytes[0], }
}

///|
fn[T : @io.Bytewise] write_serialized_array(
  writer : @io.TarFileWriter,
  name : String,
  values : ArrayView[T],
) -> Unit raise {
  writer.write_element_count64(name, values.length().to_uint64())
  writer.write_from(name, values)
}

///|
fn check_serialized_width(
  expected_width : Int32?,
  actual_width : Int32,
) -> Unit raise {
  match expected_width {
    Some(width) if width != actual_width =>
      raise @base.exception("invalid serialized width")
    _ => ()
  }
}

///|
/// Reads the turn vectors from their named entries in an archive.
pub fn read(
  reader : @io.TarFileReader,
  name : String,
  turn_data : TurnDataContainerImpl,
) -> Unit raise {
  turn_data.read(() => {
    let turn_instructions : Array[TurnInstruction] = []
    let lane_data_ids : Array[@base.LaneDataID] = []
    let entry_class_ids : Array[@base.EntryClassID] = []
    let pre_turn_bearings : Array[TurnBearing] = []
    let post_turn_bearings : Array[TurnBearing] = []
    @io.read_tar_array(reader, name + "/turn_instructions", turn_instructions)
    @io.read_tar_array(reader, name + "/lane_data_ids", lane_data_ids)
    @io.read_tar_array(reader, name + "/entry_class_ids", entry_class_ids)
    @io.read_tar_array(reader, name + "/pre_turn_bearings", pre_turn_bearings)
    @io.read_tar_array(reader, name + "/post_turn_bearings", post_turn_bearings)
    (
      turn_instructions, lane_data_ids, entry_class_ids, pre_turn_bearings, post_turn_bearings,
    )
  })
}

///|
/// Writes turn vectors to the named entries in an archive.
pub fn write(
  writer : @io.TarFileWriter,
  name : String,
  turn_data : TurnDataContainerImpl,
) -> Unit raise {
  turn_data.write((turn_instructions, lane_data_ids, entry_class_ids, pre, post) => {
    write_serialized_array(
      writer,
      name + "/turn_instructions",
      turn_instructions,
    )
    write_serialized_array(writer, name + "/lane_data_ids", lane_data_ids)
    write_serialized_array(writer, name + "/entry_class_ids", entry_class_ids)
    write_serialized_array(writer, name + "/pre_turn_bearings", pre)
    write_serialized_array(writer, name + "/post_turn_bearings", post)
  })
}
