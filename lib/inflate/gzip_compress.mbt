// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/server/connection.cpp

///|
priv struct BitWriter {
  output : @buffer.Buffer
  mut pending : Int32
  mut used : Int32
}

///|
fn BitWriter::write_bits(
  self : BitWriter,
  value : Int32,
  width : Int32,
) -> Unit {
  self.pending = self.pending | (value << self.used)
  self.used += width
  while self.used >= 8 {
    self.output.write_byte(self.pending.to_byte())
    self.pending = self.pending >> 8
    self.used -= 8
  }
}

///|
fn reverse_bits(value : Int32, width : Int32) -> Int32 {
  let mut reversed = 0
  for bit in 0..<width {
    reversed = (reversed << 1) | ((value >> bit) & 1)
  }
  reversed
}

///|
let fixed_write_codes : FixedArray[Int32] = FixedArray::makei(288, symbol => {
  reverse_bits(
    fixed_literal_tree.codes[symbol],
    fixed_literal_tree.lengths[symbol],
  )
})

///|
fn BitWriter::write_literal(self : BitWriter, symbol : Int32) -> Unit {
  self.write_bits(fixed_write_codes[symbol], fixed_literal_tree.lengths[symbol])
}

///|
fn range_symbol(bases : Array[Int32], value : Int32) -> Int32 {
  let mut index = bases.length() - 1
  while value < bases[index] {
    index -= 1
  }
  index
}

///|
fn BitWriter::write_match(
  self : BitWriter,
  length : Int32,
  distance : Int32,
) -> Unit {
  let length_code = range_symbol(length_bases, length)
  self.write_literal(257 + length_code)
  self.write_bits(length - length_bases[length_code], length_extra[length_code])
  let distance_code = range_symbol(distance_bases, distance)
  self.write_bits(reverse_bits(distance_code, 5), 5)
  self.write_bits(
    distance - distance_bases[distance_code],
    distance_extra[distance_code],
  )
}

///|
const WINDOW_SIZE = 32768

///|
fn match_slot(input : Bytes, start : Int32) -> Int32 {
  let a = input[start].to_int()
  let b = input[start + 1].to_int()
  let c = input[start + 2].to_int()
  ((a * 251 + b) * 251 + c) & (WINDOW_SIZE - 1)
}

///|
fn write_fixed_block(writer : BitWriter, input : Bytes) -> Unit {
  writer.write_bits(0b011, 3)
  let size = input.length()
  // One recent candidate per hash bounds the work in the match search.
  let recent = FixedArray::make(WINDOW_SIZE, -1)
  for start = 0; start < size; {
    let mut length = 0
    let mut distance = 0
    if size - start >= 3 {
      let previous = recent[match_slot(input, start)]
      if previous >= 0 {
        distance = start - previous
        if distance <= WINDOW_SIZE {
          let limit = (size - start).min(258)
          while length < limit &&
                input[previous + length] == input[start + length] {
            length += 1
          }
        }
      }
    }
    let end = if length >= 3 {
      writer.write_match(length, distance)
      start + length
    } else {
      writer.write_literal(input[start].to_int())
      start + 1
    }
    for position in start..<end.min(size - 2) {
      recent[match_slot(input, position)] = position
    }
    continue end
  }
  writer.write_literal(256)
  if writer.used != 0 {
    writer.output.write_byte(writer.pending.to_byte())
  }
}

///|
fn write_le32(output : @buffer.Buffer, value : UInt32) -> Unit {
  for byte in 0..<4 {
    output.write_byte((value >> (byte * 8)).to_byte())
  }
}

///|
/// Encode one gzip member with a fixed Huffman block and a deterministic header.
pub fn gzip_compress(input : Bytes) -> Bytes {
  let output = @buffer.Buffer()
  output.write_bytes(b"\x1f\x8b\x08\x00\x00\x00\x00\x00\x04\xff")
  write_fixed_block({ output, pending: 0, used: 0, }, input)
  write_le32(output, crc32(0, input[:]))
  write_le32(output, input.length().reinterpret_as_uint())
  output.to_bytes()
}
