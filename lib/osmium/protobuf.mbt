// MoonRoute infrastructure, no OSRM source.

///|
priv struct Proto {
  bytes : BytesView
  mut offset : Int32
}

///|
fn Proto::new(bytes : BytesView) -> Proto {
  { bytes, offset: 0, }
}

///|
fn Proto::has_next(self : Proto) -> Bool {
  self.offset < self.bytes.length()
}

///|
fn Proto::take(self : Proto, count : Int32) -> BytesView raise OsmError {
  if count > self.bytes.length() - self.offset {
    raise OsmError("truncated protobuf field")
  }
  let start = self.offset
  self.offset += count
  self.bytes[start:self.offset]
}

///|
fn Proto::varint(self : Proto) -> UInt64 raise OsmError {
  let mut value = 0UL
  for i in 0..<10 {
    if !self.has_next() {
      raise OsmError("truncated protobuf varint")
    }
    let byte = self.bytes[self.offset].to_uint64()
    self.offset += 1
    if i == 9 && byte > 1UL {
      raise OsmError("protobuf varint overflow")
    }
    value = value | ((byte & 127UL) << (7 * i))
    if byte < 128UL {
      return value
    }
  }
  raise OsmError("protobuf varint overflow")
}

///|
fn Proto::field(self : Proto) -> (Int32, Int32) raise OsmError {
  let key = self.varint()
  let number = key >> 3
  if number == 0UL || number > 536870911UL {
    raise OsmError("invalid protobuf field number")
  }
  (number.to_int(), (key & 7UL).to_int())
}

///|
fn Proto::number(self : Proto, wire : Int32) -> UInt64 raise OsmError {
  if wire != 0 {
    raise OsmError("expected protobuf varint")
  }
  self.varint()
}

///|
fn Proto::message(self : Proto, wire : Int32) -> BytesView raise OsmError {
  if wire != 2 {
    raise OsmError("expected length-delimited protobuf field")
  }
  let count = self.varint()
  if count > (self.bytes.length() - self.offset).to_uint64() {
    raise OsmError("truncated protobuf field")
  }
  self.take(count.to_int())
}

///|
fn Proto::repeated(
  self : Proto,
  wire : Int32,
  dest : Array[UInt64],
) -> Unit raise OsmError {
  if wire == 0 {
    dest.push(self.varint())
  } else {
    let packed = Proto::new(self.message(wire))
    while packed.has_next() {
      dest.push(packed.varint())
    }
  }
}

///|
fn Proto::skip(
  self : Proto,
  field : Int32,
  wire : Int32,
) -> Unit raise OsmError {
  match wire {
    0 => ignore(self.varint())
    1 => ignore(self.take(8))
    2 => ignore(self.message(2))
    3 => {
      let groups = [field]
      while !groups.is_empty() {
        let (next_field, next_wire) = self.field()
        match next_wire {
          3 => groups.push(next_field)
          4 =>
            if groups.pop() != Some(next_field) {
              raise OsmError("mismatched protobuf group")
            }
          _ => self.skip(next_field, next_wire)
        }
      }
    }
    5 => ignore(self.take(4))
    _ => raise OsmError("invalid protobuf wire type")
  }
}

///|
fn zigzag(value : UInt64) -> Int64 {
  (value >> 1).reinterpret_as_int64() ^
  (0L - (value & 1UL).reinterpret_as_int64())
}

///|
fn pbf_string(bytes : BytesView) -> String raise OsmError {
  @utf8.decode(bytes, ignore_bom=false) catch {
    _ => raise OsmError("invalid UTF-8 in protobuf string")
  }
}

///|
fn narrow_coordinate(value : Int64) -> Int32 raise OsmError {
  if value < -2147483648L || value > 2147483647L {
    raise OsmError("coordinate exceeds the fixed-point range")
  }
  value.to_int()
}

///|
fn checked_add(a : Int64, b : Int64) -> Int64 raise OsmError {
  let sum = a + b
  if (b > 0L && sum < a) || (b < 0L && sum > a) {
    raise OsmError("integer overflow")
  }
  sum
}

///|
fn scale(value : Int64, multiplier : Int64) -> Int64 raise OsmError {
  if value > 9223372036854775807L / multiplier ||
    value < -9223372036854775808L / multiplier {
    raise OsmError("integer overflow")
  }
  value * multiplier
}
