// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/hint.hpp, src/engine/hint.cpp
// Original copyright notice retained below.
//
// Copyright (c) 2017, Project OSRM contributors
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
// Redistributions of source code must retain the above copyright notice, this list
// of conditions and the following disclaimer.
//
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
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
// ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
pub const ENCODED_SEGMENT_HINT_SIZE : Int32 = 112

///|
const DEPRECATED_DATA_SIZE : Int32 = 80

///|
/// A deprecated routing hint retained for compatibility with existing clients.
#derive(Eq, Debug)
pub(all) struct SegmentHint {
  deprecated_data : Bytes
  data_checksum : UInt32
}

///|
pub fn SegmentHint::new(
  deprecated_data~ : Bytes = Bytes::make(DEPRECATED_DATA_SIZE, 0),
  data_checksum~ : UInt32 = 0U,
) -> SegmentHint raise @base.Exception {
  if deprecated_data.length() != DEPRECATED_DATA_SIZE {
    raise @base.exception("invalid segment hint payload size")
  }
  { deprecated_data, data_checksum, }
}

///|
pub fn SegmentHint::is_valid(
  self : SegmentHint,
  _new_input_coordinates : @geo.Coordinate,
  facade : &BaseDataFacade,
) -> Bool {
  facade.get_check_sum() == self.data_checksum
}

///|
pub fn SegmentHint::to_base64(self : SegmentHint) -> String {
  let bytes = self.deprecated_data.to_array()
  for shift in [0, 8, 16, 24] {
    bytes.push((self.data_checksum >> shift).to_byte())
  }
  let encoded = @engine_types.encode_base64(bytes)
  encoded.replace_all(old="+", new="-").replace_all(old="/", new="_")
}

///|
pub fn SegmentHint::from_base64(
  encoded_hint : String,
) -> SegmentHint raise @base.Exception {
  if encoded_hint.length() != ENCODED_SEGMENT_HINT_SIZE {
    raise @base.exception("invalid segment hint size")
  }
  let encoded = encoded_hint
    .replace_all(old="-", new="+")
    .replace_all(old="_", new="/")
  let bytes = @engine_types.decode_base64(encoded)
  bytes.resize(DEPRECATED_DATA_SIZE + 4, 0)
  let deprecated_data = Bytes::from_array(bytes[:DEPRECATED_DATA_SIZE])
  let data_checksum = bytes[DEPRECATED_DATA_SIZE].to_uint() |
    (bytes[DEPRECATED_DATA_SIZE + 1].to_uint() << 8) |
    (bytes[DEPRECATED_DATA_SIZE + 2].to_uint() << 16) |
    (bytes[DEPRECATED_DATA_SIZE + 3].to_uint() << 24)
  { deprecated_data, data_checksum, }
}

///|
pub impl Show for SegmentHint with fn output(self, logger) {
  logger.write_string(self.to_base64())
}

///|
#derive(Eq, Debug)
pub(all) struct Hint {
  segment_hints : Array[SegmentHint]
}

///|
pub fn Hint::new(segment_hints~ : Array[SegmentHint] = []) -> Hint {
  { segment_hints, }
}

///|
pub fn Hint::is_valid(
  self : Hint,
  new_input_coordinates : @geo.Coordinate,
  facade : &BaseDataFacade,
) -> Bool {
  self.segment_hints.all(seg_hint => {
    seg_hint.is_valid(new_input_coordinates, facade)
  })
}

///|
pub fn Hint::to_base64(self : Hint) -> String {
  let output = StringBuilder()
  for hint in self.segment_hints {
    output.write_string(hint.to_base64())
  }
  output.to_string()
}

///|
pub fn Hint::from_base64(encoded_hint : String) -> Hint raise @base.Exception {
  if encoded_hint.length() % ENCODED_SEGMENT_HINT_SIZE != 0 {
    raise @base.exception("invalid hint size")
  }
  let count = encoded_hint.length() / ENCODED_SEGMENT_HINT_SIZE
  let segment_hints = Array::makei(count, i => {
    let start = i * ENCODED_SEGMENT_HINT_SIZE
    let end = start + ENCODED_SEGMENT_HINT_SIZE
    SegmentHint::from_base64(encoded_hint[start:end].to_owned())
  })
  { segment_hints, }
}
