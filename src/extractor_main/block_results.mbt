// MoonRoute infrastructure, no OSRM source.

///|
fn encode_block_results(
  ways : Array[@profile_api.ExtractionWay],
  obstacles : Array[(Int64, @osm_ext.Obstacle)],
  capacity : Int32,
) -> Bytes? {
  let writer = @buffer.Buffer()
  writer.write_int_le(obstacles.length())
  for (id, obstacle) in obstacles {
    writer.write_int64_le(id)
    let kind = match obstacle.kind {
      Combined(bits) => 0x10000 | bits.to_int()
      _ =>
        match @osm_ext.Type::or(obstacle.kind, None) {
          Combined(bits) => bits.to_int()
          _ => 0
        }
    }
    writer.write_int_le(kind)
    writer.write_byte(
      match obstacle.direction {
        None => 0
        Forward => 1
        Backward => 2
        Both => 3
      },
    )
    writer.write_float_le(obstacle.duration)
    writer.write_float_le(obstacle.weight)
    if writer.length() > capacity {
      return None
    }
  }
  writer.write_int_le(ways.length())
  for way in ways {
    writer.write_way_result(way)
    if writer.length() > capacity {
      return None
    }
  }
  Some(writer.to_bytes())
}

///|
fn @buffer.Buffer::write_way_string(self : Self, value : String) -> Unit {
  let bytes = @utf8.encode(value)
  self.write_int_le(bytes.length())
  self.write_bytesview(bytes[:])
}

///|
fn @buffer.Buffer::write_way_classes(
  self : Self,
  classes : Map[String, Bool],
) -> Unit {
  self.write_int_le(classes.length())
  for name, enabled in classes {
    self.write_way_string(name)
    self.write_byte(if enabled { 1 } else { 0 })
  }
}

///|
fn @buffer.Buffer::write_way_result(
  self : Self,
  way : @profile_api.ExtractionWay,
) -> Unit {
  self.write_double_le(way.forward_speed)
  self.write_double_le(way.backward_speed)
  self.write_double_le(way.forward_rate)
  self.write_double_le(way.backward_rate)
  self.write_double_le(way.duration)
  self.write_double_le(way.weight)
  self.write_way_string(way.name)
  self.write_way_string(way.forward_ref)
  self.write_way_string(way.backward_ref)
  self.write_way_string(way.pronunciation)
  self.write_way_string(way.destinations)
  self.write_way_string(way.exits)
  self.write_way_string(way.turn_lanes_forward)
  self.write_way_string(way.turn_lanes_backward)
  self.write_way_classes(way.forward_classes)
  self.write_way_classes(way.backward_classes)
  self.write_byte(way.forward_travel_mode)
  self.write_byte(way.backward_travel_mode)
  self.write_byte(way.highway_turn_classification)
  self.write_byte(way.access_turn_classification)
  let road = way.road_classification
  self.write_byte(road.get_class())
  self.write_byte(road.get_number_of_lanes())
  let flags : ArrayView[Bool] = [
    road.is_motorway_class() || road.is_ramp_class(),
    road.is_link_class(),
    road.is_low_priority_road_class(),
    way.roundabout,
    way.circular,
    way.is_startpoint,
    way.forward_restricted,
    way.backward_restricted,
    way.is_left_hand_driving,
  ]
  let mut packed = 0
  for index, flag in flags {
    if flag {
      packed = packed | (1 << index)
    }
  }
  self.write_uint16_le(packed.to_uint16())
}

///|
fn decode_block_results(
  bytes : Bytes,
) -> (Array[@profile_api.ExtractionWay], Array[(Int64, @osm_ext.Obstacle)]) raise {
  let reader = @io.BufferReader::new(bytes)
  let obstacles = []
  let obstacle_count : Int32 = reader.read_into()
  for _ in 0..<obstacle_count {
    let id : Int64 = reader.read_into()
    let kind_code : Int32 = reader.read_into()
    let direction_code : Byte = reader.read_into()
    let kind = match kind_code {
      0x01C0 => @osm_ext.Type::Turning
      0x01C1 => @osm_ext.Type::Incompressible
      0xFFFF => @osm_ext.Type::All
      _ => {
        let mut kind = @osm_ext.Type::Combined(kind_code.to_uint16())
        if kind_code < 0x10000 {
          for (_, candidate) in @osm_ext.enum_type_initializer_list {
            if candidate.or(None) == kind {
              kind = candidate
              break
            }
          }
        }
        kind
      }
    }
    let direction : @osm_ext.Direction = match direction_code {
      0 => None
      1 => Forward
      2 => Backward
      3 => Both
      _ => raise @base.exception("invalid PBF block obstacle direction")
    }
    let duration : Float = reader.read_into()
    let weight : Float = reader.read_into()
    obstacles.push(
      (id, @osm_ext.Obstacle::new(kind, direction~, duration~, weight~)),
    )
  }
  let ways = []
  let way_count : Int32 = reader.read_into()
  for _ in 0..<way_count {
    ways.push(reader.read_way_result())
  }
  guard reader.get_position() == bytes.length() else {
    raise @base.exception("unexpected PBF block result size")
  }
  (ways, obstacles)
}

///|
fn @io.BufferReader::read_way_string(self : Self) -> String raise {
  let length : Int32 = self.read_into()
  let bytes : Array[Byte] = self.read_into(width=length)
  @utf8.decode(Bytes::from_array(bytes[:])[:])
}

///|
fn @io.BufferReader::read_way_classes(self : Self) -> Map[String, Bool] raise {
  let count : Int32 = self.read_into()
  let classes = Map([])
  for _ in 0..<count {
    let name = self.read_way_string()
    let enabled : Bool = self.read_into()
    classes[name] = enabled
  }
  classes
}

///|
fn @io.BufferReader::read_way_result(
  self : Self,
) -> @profile_api.ExtractionWay raise {
  let forward_speed = self.read_into()
  let backward_speed = self.read_into()
  let forward_rate = self.read_into()
  let backward_rate = self.read_into()
  let duration = self.read_into()
  let weight = self.read_into()
  let name = self.read_way_string()
  let forward_ref = self.read_way_string()
  let backward_ref = self.read_way_string()
  let pronunciation = self.read_way_string()
  let destinations = self.read_way_string()
  let exits = self.read_way_string()
  let turn_lanes_forward = self.read_way_string()
  let turn_lanes_backward = self.read_way_string()
  let forward_classes = self.read_way_classes()
  let backward_classes = self.read_way_classes()
  let forward_travel_mode = self.read_into()
  let backward_travel_mode = self.read_into()
  let highway_turn_classification = self.read_into()
  let access_turn_classification = self.read_into()
  let road_class = self.read_into()
  let road_lanes = self.read_into()
  let flags : UInt16 = self.read_into()
  fn flag(index : Int32) -> Bool {
    (flags.to_int() & (1 << index)) != 0
  }
  {
    forward_speed,
    backward_speed,
    forward_rate,
    backward_rate,
    duration,
    weight,
    name,
    forward_ref,
    backward_ref,
    pronunciation,
    destinations,
    exits,
    turn_lanes_forward,
    turn_lanes_backward,
    forward_classes,
    backward_classes,
    forward_travel_mode,
    backward_travel_mode,
    highway_turn_classification,
    access_turn_classification,
    road_classification: @model.RoadClassification::with_values(
      flag(0),
      flag(1),
      flag(2),
      road_class,
      road_lanes,
    ),
    roundabout: flag(3),
    circular: flag(4),
    is_startpoint: flag(5),
    forward_restricted: flag(6),
    backward_restricted: flag(7),
    is_left_hand_driving: flag(8),
  }
}
