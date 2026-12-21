// MoonRoute infrastructure, no OSRM source.

///|
pub suberror InflateError {
  InflateError(String)
}

///|
pub fn InflateError::to_string(self : InflateError) -> String {
  match self {
    InflateError(message) => message
  }
}

///|
pub fn inflate(
  input : BytesView,
  max_output? : Int32,
) -> Bytes raise InflateError {
  let (result, consumed) = inflate_raw(input, max_output)
  if consumed != input.length() {
    raise InflateError("trailing data after end of stream")
  }
  result
}

///|
fn inflate_raw(
  input : BytesView,
  max_output : Int32?,
) -> (Bytes, Int32) raise InflateError {
  check_output_limit(0, max_output)
  let reader = BitReader::new(input)
  let output = decode_blocks(reader, max_output)
  (output, reader.consumed_bytes())
}

///|
priv trait DeflateInput {
  fn read_bits(Self, Int32) -> Int32 raise InflateError
  fn lookup(Self, Huffman) -> Int32
  fn align(Self) -> Unit
}

///|
fn[R : DeflateInput] decode_blocks(
  reader : R,
  max_output : Int32?,
) -> Bytes raise InflateError {
  let output : Array[Byte] = []
  let mut finished = false
  while !finished {
    let last = reader.read_bits(1) == 1
    let kind = reader.read_bits(2)
    if kind == 0 {
      reader.align()
      let length = reader.read_bits(16)
      let inverse = reader.read_bits(16)
      if (length ^ 0xFFFF) != inverse {
        raise InflateError("invalid stored block lengths")
      }
      for _ in 0..<length {
        check_output_limit(output.length() + 1, max_output)
        output.push(reader.read_bits(8).to_byte())
      }
    } else if kind == 1 {
      decode_compressed_block(
        reader, output, max_output, fixed_literal_tree, fixed_distance_tree,
      )
    } else if kind == 2 {
      let (literal_tree, distance_tree) = read_dynamic_trees(reader)
      decode_compressed_block(
        reader, output, max_output, literal_tree, distance_tree,
      )
    } else {
      raise InflateError("invalid block type")
    }
    finished = last
  }
  Bytes::from_array(output)
}

///|
priv struct Huffman {
  lengths : Array[Int32]
  codes : Array[Int32]
  counts : Array[Int32]
  first_codes : Array[Int32]
  first_symbols : Array[Int32]
  symbols : Array[Int32]
  lookup_symbols : Array[Int32]
  lookup_lengths : Array[Int32]
  max_length : Int32
}

///|
fn make_huffman(lengths : Array[Int32]) -> Huffman {
  let counts = Array::make(16, 0)
  // An empty alphabet has a one-bit invalid code.
  let mut max_length = 1
  for length in lengths {
    if length > 0 && length <= 15 {
      counts[length] += 1
      if length > max_length {
        max_length = length
      }
    }
  }
  let first_codes = Array::make(16, 0)
  let first_symbols = Array::make(16, 0)
  let mut code = 0
  let mut symbol_offset = 0
  for bits in 1..<=15 {
    code = (code + counts[bits - 1]) << 1
    first_codes[bits] = code
    first_symbols[bits] = symbol_offset
    symbol_offset += counts[bits]
  }
  let symbols = Array::make(symbol_offset, 0)
  let codes = Array::make(lengths.length(), 0)
  let next_codes = first_codes.copy()
  for symbol in 0..<lengths.length() {
    let length = lengths[symbol]
    if length > 0 {
      let offset = first_symbols[length] +
        next_codes[length] -
        first_codes[length]
      symbols[offset] = symbol
      codes[symbol] = next_codes[length]
      next_codes[length] += 1
    }
  }
  let lookup_symbols = Array::make(1 << 9, -1)
  let lookup_lengths = Array::make(1 << 9, 0)
  for length in 1..<=9 {
    let first = first_codes[length]
    let offset = first_symbols[length]
    for rank in 0..<counts[length] {
      let reversed = reverse_code(first + rank, length)
      let symbol = symbols[offset + rank]
      let mut index = reversed
      while index < lookup_symbols.length() {
        lookup_symbols[index] = symbol
        lookup_lengths[index] = length
        index += 1 << length
      }
    }
  }
  {
    lengths,
    codes,
    counts,
    first_codes,
    first_symbols,
    symbols,
    lookup_symbols,
    lookup_lengths,
    max_length,
  }
}

///|
fn reverse_code(code : Int32, length : Int32) -> Int32 {
  let mut reversed = 0
  for bit in 0..<length {
    reversed = (reversed << 1) | ((code >> bit) & 1)
  }
  reversed
}

///|
impl DeflateInput for BitReader with fn lookup(reader, tree) {
  let index = reader.peek_bits(9)
  let symbol = tree.lookup_symbols[index]
  let length = tree.lookup_lengths[index]
  if symbol < 0 || length > reader.buffered {
    return -1
  }
  reader.skip_bits(length)
  symbol
}

///|
fn[R : DeflateInput] decode_symbol(
  reader : R,
  tree : Huffman,
  message : String,
) -> Int32 raise InflateError {
  let symbol = reader.lookup(tree)
  if symbol >= 0 {
    return symbol
  }
  let mut code = 0
  for length in 1..<=tree.max_length {
    code = (code << 1) | reader.read_bits(1)
    let first = tree.first_codes[length]
    let offset = code - first
    if offset >= 0 && offset < tree.counts[length] {
      return tree.symbols[tree.first_symbols[length] + offset]
    }
  }
  raise InflateError(message)
}

///|
let fixed_literal_tree : Huffman = make_huffman(
  Array::makei(288, i => {
    if i <= 143 {
      8
    } else if i <= 255 {
      9
    } else if i <= 279 {
      7
    } else {
      8
    }
  }),
)

///|
let fixed_distance_tree : Huffman = make_huffman(Array::make(32, 5))

///|
let length_bases : Array[Int32] = [
  3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83,
  99, 115, 131, 163, 195, 227, 258,
]

///|
let length_extra : Array[Int32] = [
  0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5,
  5, 0,
]

///|
let distance_bases : Array[Int32] = [
  1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769,
  1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577,
]

///|
let distance_extra : Array[Int32] = [
  0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11,
  12, 12, 13, 13,
]

///|
fn[R : DeflateInput] decode_compressed_block(
  reader : R,
  output : Array[Byte],
  max_output : Int32?,
  literal_tree : Huffman,
  distance_tree : Huffman,
) -> Unit raise InflateError {
  let mut ended = false
  while !ended {
    let symbol = decode_symbol(
      reader, literal_tree, "invalid literal/length code",
    )
    if symbol < 256 {
      check_output_limit(output.length() + 1, max_output)
      output.push(symbol.to_byte())
    } else if symbol == 256 {
      ended = true
    } else {
      let length_index = symbol - 257
      if length_index < 0 || length_index >= length_bases.length() {
        raise InflateError("invalid literal/length code")
      }
      let length = length_bases[length_index] +
        reader.read_bits(length_extra[length_index])
      let distance_symbol = decode_symbol(
        reader, distance_tree, "invalid distance code",
      )
      if distance_symbol >= distance_bases.length() {
        raise InflateError("invalid distance code")
      }
      let distance = distance_bases[distance_symbol] +
        reader.read_bits(distance_extra[distance_symbol])
      if distance > output.length() || distance > 32768 {
        raise InflateError("invalid distance too far back")
      }
      check_output_limit(output.length() + length, max_output)
      for _ in 0..<length {
        output.push(output[output.length() - distance])
      }
    }
  }
}

///|
fn[R : DeflateInput] read_dynamic_trees(
  reader : R,
) -> (Huffman, Huffman) raise InflateError {
  let literal_count = reader.read_bits(5) + 257
  let distance_count = reader.read_bits(5) + 1
  let code_count = reader.read_bits(4) + 4
  if literal_count > 286 || distance_count > 32 {
    raise InflateError("too many length or distance symbols")
  }
  let order : Array[Int32] = [
    16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15,
  ]
  let code_lengths = Array::make(19, 0)
  for i in 0..<code_count {
    code_lengths[order[i]] = reader.read_bits(3)
  }
  validate_huffman(code_lengths, "invalid code lengths set", false, false)
  let code_tree = make_huffman(code_lengths)
  let all_lengths = Array::make(literal_count + distance_count, 0)
  let mut position = 0
  while position < all_lengths.length() {
    let symbol = decode_symbol(reader, code_tree, "invalid code lengths set")
    if symbol <= 15 {
      all_lengths[position] = symbol
      position += 1
    } else {
      let repeat = if symbol == 16 {
        if position == 0 {
          raise InflateError("invalid bit length repeat")
        }
        reader.read_bits(2) + 3
      } else if symbol == 17 {
        reader.read_bits(3) + 3
      } else if symbol == 18 {
        reader.read_bits(7) + 11
      } else {
        raise InflateError("invalid bit length repeat")
      }
      if position + repeat > all_lengths.length() {
        raise InflateError("invalid bit length repeat")
      }
      let value = if symbol == 16 { all_lengths[position - 1] } else { 0 }
      for _ in 0..<repeat {
        all_lengths[position] = value
        position += 1
      }
    }
  }
  let literal_lengths = all_lengths[:literal_count].to_owned()
  let distance_lengths = all_lengths[literal_count:].to_owned()
  if literal_lengths[256] == 0 {
    raise InflateError("invalid literal/lengths set")
  }
  validate_huffman(literal_lengths, "invalid literal/lengths set", true, false)
  validate_huffman(distance_lengths, "invalid distances set", true, true)
  (make_huffman(literal_lengths), make_huffman(distance_lengths))
}

///|
fn validate_huffman(
  lengths : Array[Int32],
  message : String,
  allow_single : Bool,
  allow_empty : Bool,
) -> Unit raise InflateError {
  let counts = Array::make(16, 0)
  let mut symbol_count = 0
  for length in lengths {
    if length > 0 {
      counts[length] += 1
      symbol_count += 1
    }
  }
  if symbol_count == 0 && !allow_empty {
    raise InflateError(message)
  }
  if symbol_count == 0 {
    return
  }
  let mut remaining = 1
  for bits in 1..<=15 {
    remaining = remaining * 2 - counts[bits]
    if remaining < 0 {
      raise InflateError(message)
    }
  }
  if remaining != 0 && !(allow_single && symbol_count == 1 && counts[1] == 1) {
    raise InflateError(message)
  }
}

///|
pub fn zlib_decompress(
  input : BytesView,
  max_output? : Int32,
) -> Bytes raise InflateError {
  if input.length() < 2 {
    raise InflateError("unexpected end of input")
  }
  let cmf = input[0].to_int()
  let flg = input[1].to_int()
  if (cmf & 15) != 8 {
    raise InflateError("unknown compression method")
  }
  if cmf >> 4 > 7 {
    raise InflateError("invalid window size")
  }
  if ((cmf << 8) | flg) % 31 != 0 {
    raise InflateError("incorrect header check")
  }
  if (flg & 32) != 0 {
    raise InflateError("preset dictionary not supported")
  }
  if input.length() < 6 {
    raise InflateError("unexpected end of input")
  }
  let (result, consumed) = inflate_raw(input[2:], max_output)
  let trailer = consumed + 2
  if trailer + 4 < input.length() {
    raise InflateError("trailing data after end of stream")
  }
  if trailer + 4 > input.length() {
    raise InflateError("unexpected end of input")
  }
  if adler32(1, result[:]) != read_be32(input, trailer) {
    raise InflateError("incorrect data check")
  }
  result
}

///|
pub fn gzip_decompress(
  input : BytesView,
  max_output? : Int32,
) -> Bytes raise InflateError {
  if input.length() == 0 {
    raise InflateError("unexpected end of input")
  }
  let output : Array[Byte] = []
  let mut offset = 0
  while offset < input.length() {
    let decoded_member = read_gzip_member(
      input[offset:],
      remaining_limit(max_output, output.length()),
    )
    for byte in decoded_member.0 {
      output.push(byte)
    }
    offset += decoded_member.1
  }
  if offset != input.length() {
    raise InflateError("incorrect header check")
  }
  Bytes::from_array(output)
}

///|
fn read_gzip_member(
  input : BytesView,
  max_output : Int32?,
) -> (Bytes, Int32) raise InflateError {
  if input.length() < 18 {
    raise InflateError("unexpected end of input")
  }
  if input[0].to_int() != 31 || input[1].to_int() != 139 {
    raise InflateError("incorrect header check")
  }
  if input[2].to_int() != 8 {
    raise InflateError("unknown compression method")
  }
  let flags = input[3].to_int()
  if (flags & 0xE0) != 0 {
    raise InflateError("unknown header flags set")
  }
  let mut header_end = 10
  if (flags & 4) != 0 {
    if header_end + 2 > input.length() {
      raise InflateError("unexpected end of input")
    }
    let extra_length = input[header_end].to_int() |
      (input[header_end + 1].to_int() << 8)
    header_end += 2
    if header_end + extra_length > input.length() {
      raise InflateError("unexpected end of input")
    }
    header_end += extra_length
  }
  if (flags & 8) != 0 {
    header_end = skip_zero_terminated(input, header_end)
  }
  if (flags & 16) != 0 {
    header_end = skip_zero_terminated(input, header_end)
  }
  if (flags & 2) != 0 {
    if header_end + 2 > input.length() {
      raise InflateError("unexpected end of input")
    }
    let expected = input[header_end].to_int() |
      (input[header_end + 1].to_int() << 8)
    if (crc32(0, input[:header_end]) & 0xFFFFU) !=
      expected.reinterpret_as_uint() {
      raise InflateError("header crc mismatch")
    }
    header_end += 2
  }
  let (result, consumed) = inflate_raw(input[header_end:], max_output)
  let trailer = header_end + consumed
  if trailer + 8 > input.length() {
    raise InflateError("unexpected end of input")
  }
  if crc32(0, result[:]) != read_le32(input, trailer) {
    raise InflateError("incorrect data check")
  }
  if result.length().reinterpret_as_uint() != read_le32(input, trailer + 4) {
    raise InflateError("incorrect length check")
  }
  (result, trailer + 8)
}

///|
fn remaining_limit(limit : Int32?, produced : Int32) -> Int32? {
  match limit {
    Some(maximum) => Some(maximum - produced)
    None => None
  }
}

///|
fn skip_zero_terminated(
  data : BytesView,
  start : Int32,
) -> Int32 raise InflateError {
  let mut position = start
  while position < data.length() && data[position].to_int() != 0 {
    position += 1
  }
  if position == data.length() {
    raise InflateError("unexpected end of input")
  }
  position + 1
}

///|
priv struct BitReader {
  data : BytesView
  mut next : Int32
  mut bits : Int32
  mut buffered : Int32
}

///|
fn BitReader::new(data : BytesView) -> BitReader {
  { data, next: 0, bits: 0, buffered: 0, }
}

///|
impl DeflateInput for BitReader with fn read_bits(self, count) {
  let value = self.peek_bits(count)
  if count > self.buffered {
    raise InflateError("unexpected end of input")
  }
  self.skip_bits(count)
  value
}

///|
// Requests are at most 16 bits. Appending two bytes to at most 15
// pending bits keeps the sign bit clear and zero-extends short peeks.
fn BitReader::peek_bits(self : BitReader, count : Int32) -> Int32 {
  if self.buffered < count {
    let pos = self.next
    let remaining = self.data.length() - pos
    if remaining >= 2 {
      let pair = self.data[pos].to_int() | (self.data[pos + 1].to_int() << 8)
      self.bits = self.bits | (pair << self.buffered)
      self.buffered += 16
      self.next += 2
    } else if remaining == 1 {
      self.bits = self.bits | (self.data[pos].to_int() << self.buffered)
      self.buffered += 8
      self.next += 1
    }
  }
  self.bits & ((1 << count) - 1)
}

///|
fn BitReader::skip_bits(self : BitReader, count : Int32) -> Unit {
  self.bits = self.bits >> count
  self.buffered -= count
}

///|
impl DeflateInput for BitReader with fn align(self) {
  self.skip_bits(self.buffered % 8)
}

///|
extend BitReader with DeflateInput::{read_bits, lookup, align}

///|
fn BitReader::consumed_bytes(self : BitReader) -> Int32 {
  // Exclude whole prefetched bytes, which can belong to a wrapper trailer.
  self.next - self.buffered / 8
}

///|
fn check_output_limit(size : Int32, limit : Int32?) -> Unit raise InflateError {
  match limit {
    Some(maximum) =>
      if size > maximum {
        raise InflateError("output limit exceeded")
      }
    None => ()
  }
}

///|
fn read_be32(data : BytesView, offset : Int32) -> UInt32 {
  (data[offset].to_uint() << 24) |
  (data[offset + 1].to_uint() << 16) |
  (data[offset + 2].to_uint() << 8) |
  data[offset + 3].to_uint()
}

///|
fn read_le32(data : BytesView, offset : Int32) -> UInt32 {
  data[offset].to_uint() |
  (data[offset + 1].to_uint() << 8) |
  (data[offset + 2].to_uint() << 16) |
  (data[offset + 3].to_uint() << 24)
}
