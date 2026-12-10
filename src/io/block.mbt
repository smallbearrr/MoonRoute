// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/block.hpp

///|
#derive(Eq, Debug)
pub(all) struct Block {
  num_entries : UInt64
  byte_size : UInt64
  offset : UInt64
}

///|
pub fn Block::default() -> Block {
  { num_entries: 0UL, byte_size: 0UL, offset: 0UL, }
}

///|
pub fn Block::new(
  num_entries : UInt64,
  byte_size : UInt64,
  offset : UInt64,
) -> Block {
  { num_entries, byte_size, offset, }
}

///|
pub fn Block::with_byte_size(num_entries : UInt64, byte_size : UInt64) -> Block {
  { num_entries, byte_size, offset: 0UL, }
}

///|
pub type NamedBlock = (String, Block)

///|
pub(open) trait BlockElement {
  fn byte_size(Self?) -> UInt64
}

///|
pub impl BlockElement for Byte with fn byte_size(_) {
  1UL
}

///|
pub impl BlockElement for Bool with fn byte_size(_) {
  1UL
}

///|
pub impl BlockElement for Int16 with fn byte_size(_) {
  2UL
}

///|
pub impl BlockElement for UInt16 with fn byte_size(_) {
  2UL
}

///|
pub impl BlockElement for Int32 with fn byte_size(_) {
  4UL
}

///|
pub impl BlockElement for UInt32 with fn byte_size(_) {
  4UL
}

///|
pub impl BlockElement for Float with fn byte_size(_) {
  4UL
}

///|
pub impl BlockElement for Int64 with fn byte_size(_) {
  8UL
}

///|
pub impl BlockElement for UInt64 with fn byte_size(_) {
  8UL
}

///|
pub impl BlockElement for Double with fn byte_size(_) {
  8UL
}

///|
pub fn[T : BlockElement] make_block(
  num_entries : UInt64,
  element_type : T?,
) -> Block {
  let element_size = BlockElement::byte_size(element_type)
  Block::new(num_entries, element_size * num_entries, 0UL)
}
