// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/packed_vector.hpp

///|
pub(open) trait PackedValue {
  fn to_word(Self) -> UInt64
  fn from_word(UInt64) -> Self
}

///|
pub impl PackedValue for UInt64 with fn to_word(value) {
  value
}

///|
pub impl PackedValue for UInt64 with fn from_word(value) {
  value
}

///|
pub impl PackedValue for UInt32 with fn to_word(value) {
  value.to_uint64()
}

///|
pub impl PackedValue for UInt32 with fn from_word(value) {
  value.to_uint()
}

///|
pub impl PackedValue for UInt16 with fn to_word(value) {
  value.to_uint64()
}

///|
pub impl PackedValue for UInt16 with fn from_word(value) {
  value.to_uint16()
}

///|
pub impl PackedValue for Byte with fn to_word(value) {
  value.to_uint64()
}

///|
pub impl PackedValue for Byte with fn from_word(value) {
  value.to_byte()
}

///|
pub impl PackedValue for Bool with fn to_word(value) {
  if value {
    1UL
  } else {
    0UL
  }
}

///|
pub impl PackedValue for Bool with fn from_word(value) {
  value != 0UL
}

///|
pub impl PackedValue for Int16 with fn to_word(value) {
  value.to_int().to_int64().reinterpret_as_uint64()
}

///|
pub impl PackedValue for Int16 with fn from_word(value) {
  Int16::reinterpret_from_uint16(value.to_uint16())
}

///|
pub impl PackedValue for Int32 with fn to_word(value) {
  value.to_int64().reinterpret_as_uint64()
}

///|
pub impl PackedValue for Int32 with fn from_word(value) {
  value.to_uint().reinterpret_as_int()
}

///|
pub impl PackedValue for Int64 with fn to_word(value) {
  value.reinterpret_as_uint64()
}

///|
pub impl PackedValue for Int64 with fn from_word(value) {
  value.reinterpret_as_int64()
}

///|
pub impl[T : PackedValue, Tag] PackedValue for @base.Alias[T, Tag] with fn to_word(
  value,
) {
  PackedValue::to_word(@base.from_alias(value))
}

///|
pub impl[T : PackedValue, Tag] PackedValue for @base.Alias[T, Tag] with fn from_word(
  value,
) {
  @base.to_alias(PackedValue::from_word(value))
}

///|
pub const BLOCK_ELEMENTS : Int32 = 64

///|
pub type PackedVectorBlock = UInt64

///|
pub type PackedVectorDifference = Int32

///|
/// Element values use the type parameter `T` and its `PackedValue` implementation.
/// `width` is the number of bits per element.
pub struct PackedVector[T] {
  width : Int32
  mut words : Array[UInt64]
  mut word_offset : Int32
  mut view_word_count : Int32?
  mut element_count : Int32
}

///|
pub type PackedVectorView[T] = PackedVector[T]

///|
pub fn[T : PackedValue] PackedVector::new(
  width~ : Int32,
  size? : Int32,
) -> PackedVector[T] raise @base.Exception {
  check_packed_width(width)
  let vector = {
    width,
    words: [],
    word_offset: 0,
    view_word_count: None,
    element_count: 0,
  }
  if size is Some(size) {
    vector.resize(size)
  }
  vector
}

///|
pub fn[T : PackedValue] PackedVector::new_filled(
  width~ : Int32,
  size : Int32,
  initial_value : T,
) -> PackedVector[T] raise @base.Exception {
  let vector = PackedVector::new(width~, size~)
  let blocks = packed_block_count(size)
  for block in 0..<blocks {
    for item in 0..<BLOCK_ELEMENTS {
      vector.set_value(block * BLOCK_ELEMENTS + item, initial_value)
    }
  }
  vector
}

///|
pub fn[T : PackedValue] PackedVector::from_array(
  width~ : Int32,
  values : ArrayView[T],
) -> PackedVector[T] raise @base.Exception {
  let vector = PackedVector::new(width~)
  vector.reserve(values.length())
  for value in values {
    vector.push_back(value)
  }
  vector
}

///|
/// Binds a writable span of existing packed words without copying it.
pub fn[T : PackedValue] PackedVector::new_view(
  width~ : Int32,
  words : Array[PackedVectorBlock],
  size : Int32,
  offset~ : Int32 = 0,
  length? : Int32,
) -> PackedVectorView[T] raise @base.Exception {
  check_packed_width(width)
  let length = length.unwrap_or(words.length() - offset)
  if offset < 0 ||
    offset > words.length() ||
    length < 0 ||
    length > words.length() - offset ||
    size < 0 ||
    length < packed_value_word_count(width, size) {
    raise @base.exception("invalid packed vector view")
  }
  {
    width,
    words,
    word_offset: offset,
    view_word_count: Some(length),
    element_count: size,
  }
}

///|
/// Copies owned words or shares the backing storage of a view.
pub fn[T] PackedVector::copy(self : PackedVector[T]) -> PackedVector[T] {
  {
    width: self.width,
    words: if self.view_word_count is Some(_) {
      self.words
    } else {
      self.words.copy()
    },
    word_offset: self.word_offset,
    view_word_count: self.view_word_count,
    element_count: self.element_count,
  }
}

///|
fn check_packed_width(width : Int32) -> Unit raise @base.Exception {
  if width < 1 || width > 64 {
    raise @base.exception("invalid packed vector width")
  }
}

///|
fn packed_block_count(size : Int32) -> Int32 {
  size / BLOCK_ELEMENTS + (if size % BLOCK_ELEMENTS == 0 { 0 } else { 1 })
}

///|
fn packed_value_word_count(width : Int32, size : Int32) -> Int32 {
  ((size.to_int64() * width.to_int64() + 63L) / 64L).to_int()
}

///|
fn packed_block_word_count(
  width : Int32,
  size : Int32,
) -> Int32 raise @base.Exception {
  if size < 0 {
    raise @base.exception("negative packed vector size")
  }
  let count = packed_block_count(size).to_int64() * width.to_int64() + 1L
  if count > 2147483647L {
    raise @base.exception("packed vector exceeds array capacity")
  }
  count.to_int()
}

///|
fn[T : PackedValue] PackedVector::mask(self : PackedVector[T]) -> UInt64 {
  if self.width == 64 {
    0xffffffffffffffffUL
  } else {
    (1UL << self.width) - 1UL
  }
}

///|
pub fn[T : PackedValue] PackedVector::size(self : PackedVector[T]) -> Int32 {
  self.element_count
}

///|
pub fn[T : PackedValue] PackedVector::value_size(
  self : PackedVector[T],
) -> Int32 {
  self.width
}

///|
pub fn[T : PackedValue] PackedVector::capacity(self : PackedVector[T]) -> Int32 {
  let words = self.view_word_count.unwrap_or(self.words.capacity())
  let elements = (words / self.width).to_int64() * BLOCK_ELEMENTS.to_int64()
  elements.min(2147483647L).to_int().max(self.element_count)
}

///|
pub fn[T : PackedValue] PackedVector::empty(self : PackedVector[T]) -> Bool {
  self.element_count == 0
}

///|
pub fn[T : PackedValue] PackedVector::reserve(
  self : PackedVector[T],
  capacity : Int32,
) -> Unit raise @base.Exception {
  if self.view_word_count is Some(_) {
    raise @base.exception("cannot reserve storage for a packed vector view")
  }
  self.words.reserve_capacity(packed_block_word_count(self.width, capacity))
}

///|
pub fn[T : PackedValue] PackedVector::resize(
  self : PackedVector[T],
  size : Int32,
) -> Unit raise @base.Exception {
  let required_words = packed_block_word_count(self.width, size)
  match self.view_word_count {
    Some(length) => {
      if required_words > length {
        raise @base.exception("cannot grow the storage of a packed vector view")
      }
      self.view_word_count = Some(required_words)
    }
    None => self.words.resize(required_words, 0UL)
  }
  self.element_count = size
}

///|
pub fn[T : PackedValue] PackedVector::push_back(
  self : PackedVector[T],
  value : T,
) -> Unit raise @base.Exception {
  let index = self.element_count
  if index == 2147483647 {
    raise @base.exception("packed vector exceeds array capacity")
  }
  let (word, _) = self.word_position(index)
  let last = word.to_int64() + 1L
  let length = self.view_word_count.unwrap_or(self.words.length()).to_int64()
  if last >= self.word_offset.to_int64() + length {
    if self.view_word_count is Some(_) {
      raise @base.exception("cannot grow the storage of a packed vector view")
    }
    let missing = last + 1L - length
    let width = self.width.to_int64()
    let required = length + (missing + width - 1L) / width * width
    if required > 2147483647L {
      raise @base.exception("packed vector exceeds array capacity")
    }
    let capacity = self.words.capacity().to_int64()
    if required > capacity {
      // The archive includes every word in the array's logical length.
      let grown_capacity = (capacity * 2L).max(required).min(2147483647L)
      self.words.reserve_capacity(grown_capacity.to_int())
    }
    self.words.resize(required.to_int(), 0UL)
  }
  self.set_value(index, value)
  self.element_count = index + 1
}

///|
fn[T] PackedVector::word_position(
  self : PackedVector[T],
  index : Int32,
) -> (Int32, Int32) {
  let bit_offset = index.to_int64() * self.width.to_int64()
  (self.word_offset + (bit_offset / 64L).to_int(), (bit_offset % 64L).to_int())
}

///|
#alias("_[_]")
pub fn[T : PackedValue] PackedVector::get(
  self : PackedVector[T],
  index : Int32,
) -> T {
  if index < 0 || index >= self.element_count {
    abort("packed vector index out of range")
  }
  let (word_index, offset) = self.word_position(index)
  let mask = self.mask()
  let lower = get_lower_half_value(
    self.words[word_index],
    mask << offset,
    offset,
  )
  let combined = if offset + self.width > 64 {
    let shift = 64 - offset
    let upper = get_upper_half_value(
      self.words[word_index + 1],
      mask >> shift,
      shift,
    )
    lower | upper
  } else {
    lower
  }
  PackedValue::from_word(combined)
}

///|
pub fn[T : PackedValue] PackedVector::at(
  self : PackedVector[T],
  index : Int32,
) -> T raise @base.Exception {
  if index < 0 || index >= self.element_count {
    raise @base.exception("packed vector index out of range")
  }
  self.get(index)
}

///|
pub fn[T : PackedValue] PackedVector::peek(
  self : PackedVector[T],
  index : Int32,
) -> T {
  self.get(index)
}

///|
#alias("_[_]=_")
pub fn[T : PackedValue] PackedVector::set(
  self : PackedVector[T],
  index : Int32,
  value : T,
) -> Unit {
  if index < 0 || index >= self.element_count {
    abort("packed vector index out of range")
  }
  self.set_value(index, value)
}

///|
fn[T : PackedValue] PackedVector::set_value(
  self : PackedVector[T],
  index : Int32,
  value : T,
) -> Unit {
  let (word_index, offset) = self.word_position(index)
  let mask = self.mask()
  let raw = PackedValue::to_word(value)
  self.words[word_index] = set_lower_value(
    self.words[word_index],
    mask << offset,
    offset,
    raw,
  )
  if offset + self.width > 64 {
    let shift = 64 - offset
    self.words[word_index + 1] = set_upper_value(
      self.words[word_index + 1],
      mask >> shift,
      shift,
      raw,
    )
  }
}

///|
pub fn[T : PackedValue] PackedVector::emplace_back(
  self : PackedVector[T],
  value : T,
) -> Unit raise @base.Exception {
  self.push_back(value)
}

///|
pub fn[T : PackedValue] PackedVector::front(self : PackedVector[T]) -> T {
  self.get(0)
}

///|
pub fn[T : PackedValue] PackedVector::back(self : PackedVector[T]) -> T {
  self.get(self.element_count - 1)
}

///|
pub fn[T : PackedValue] PackedVector::swap(
  self : PackedVector[T],
  other : PackedVector[T],
) -> Unit raise @base.Exception {
  if self.width != other.width ||
    (self.view_word_count is Some(_)) != (other.view_word_count is Some(_)) {
    raise @base.exception("incompatible packed vectors")
  }
  let words = self.words
  self.words = other.words
  other.words = words
  let count = self.element_count
  self.element_count = other.element_count
  other.element_count = count
  let word_offset = self.word_offset
  self.word_offset = other.word_offset
  other.word_offset = word_offset
  let view_word_count = self.view_word_count
  self.view_word_count = other.view_word_count
  other.view_word_count = view_word_count
}

///|
/// Random-access iterator with a writable element reference.
pub struct PackedVectorIterator[T] {
  priv vector : PackedVector[T]
  priv index : Int32
}

///|
/// Random-access iterator whose element access returns values.
pub struct PackedVectorConstIterator[T] {
  priv vector : PackedVector[T]
  priv index : Int32
}

///|
pub fn[T] PackedVectorIterator::iterator_category(
  _self : PackedVectorIterator[T],
) -> String {
  "random_access_iterator_tag"
}

///|
pub fn[T] PackedVectorIterator::iterator_concept(
  self : PackedVectorIterator[T],
) -> String {
  self.iterator_category()
}

///|
pub fn[T] PackedVectorConstIterator::iterator_category(
  _self : PackedVectorConstIterator[T],
) -> String {
  "random_access_iterator_tag"
}

///|
pub fn[T] PackedVectorConstIterator::iterator_concept(
  self : PackedVectorConstIterator[T],
) -> String {
  self.iterator_category()
}

///|
pub struct PackedVectorReference[T] {
  priv vector : PackedVector[T]
  priv index : Int32
}

///|
pub fn[T] PackedVector::reference(
  self : PackedVector[T],
  index : Int32,
) -> PackedVectorReference[T] {
  if index < 0 || index >= self.element_count {
    abort("packed vector index out of range")
  }
  { vector: self, index, }
}

///|
pub impl[T] Eq for PackedVectorReference[T] with fn equal(self, other) {
  physical_equal(self.vector, other.vector) && self.index == other.index
}

///|
pub fn[T : PackedValue] PackedVectorReference::get(
  self : PackedVectorReference[T],
) -> T {
  self.vector.get(self.index)
}

///|
pub fn[T : PackedValue] PackedVectorReference::set(
  self : PackedVectorReference[T],
  value : T,
) -> Unit {
  self.vector.set(self.index, value)
}

///|
pub fn[T : PackedValue] PackedVector::begin(
  self : PackedVector[T],
) -> PackedVectorIterator[T] {
  { vector: self, index: 0, }
}

///|
pub fn[T : PackedValue] PackedVector::end(
  self : PackedVector[T],
) -> PackedVectorIterator[T] {
  { vector: self, index: self.element_count, }
}

///|
pub fn[T : PackedValue] PackedVector::cbegin(
  self : PackedVector[T],
) -> PackedVectorConstIterator[T] {
  { vector: self, index: 0, }
}

///|
pub fn[T : PackedValue] PackedVector::cend(
  self : PackedVector[T],
) -> PackedVectorConstIterator[T] {
  { vector: self, index: self.element_count, }
}

///|
pub fn[T] PackedVectorIterator::reference(
  self : PackedVectorIterator[T],
  offset~ : PackedVectorDifference = 0,
) -> PackedVectorReference[T] {
  self.vector.reference(self.index + offset)
}

///|
pub fn[T : PackedValue] PackedVectorConstIterator::value(
  self : PackedVectorConstIterator[T],
) -> T {
  self.vector.get(self.index)
}

///|
#alias("_[_]")
pub fn[T : PackedValue] PackedVectorConstIterator::get(
  self : PackedVectorConstIterator[T],
  offset : PackedVectorDifference,
) -> T {
  self.advance(offset).value()
}

///|
pub fn[T : PackedValue] PackedVectorConstIterator::next(
  self : PackedVectorConstIterator[T],
) -> PackedVectorConstIterator[T] {
  { ..self, index: self.index + 1, }
}

///|
pub fn[T : PackedValue] PackedVectorConstIterator::previous(
  self : PackedVectorConstIterator[T],
) -> PackedVectorConstIterator[T] {
  { ..self, index: self.index - 1, }
}

///|
pub fn[T : PackedValue] PackedVectorConstIterator::advance(
  self : PackedVectorConstIterator[T],
  offset : Int32,
) -> PackedVectorConstIterator[T] {
  { ..self, index: self.index + offset, }
}

///|
pub fn[T : PackedValue] PackedVectorConstIterator::difference(
  self : PackedVectorConstIterator[T],
  other : PackedVectorConstIterator[T],
) -> Int32 {
  self.index - other.index
}

///|
pub impl[T] Eq for PackedVectorIterator[T] with fn equal(self, other) {
  self.index == other.index
}

///|
pub impl[T] Eq for PackedVectorConstIterator[T] with fn equal(self, other) {
  self.index == other.index
}

///|
pub impl[T] Compare for PackedVectorIterator[T] with fn compare(self, other) {
  self.index.compare(other.index)
}

///|
pub impl[T] Compare for PackedVectorConstIterator[T] with fn compare(
  self,
  other,
) {
  self.index.compare(other.index)
}

///|
pub fn[T : PackedValue] PackedVectorIterator::value(
  self : PackedVectorIterator[T],
) -> T {
  self.vector.get(self.index)
}

///|
#alias("_[_]")
pub fn[T : PackedValue] PackedVectorIterator::get(
  self : PackedVectorIterator[T],
  offset : Int32,
) -> T {
  self.vector.get(self.index + offset)
}

///|
pub fn[T : PackedValue] PackedVectorIterator::set(
  self : PackedVectorIterator[T],
  value : T,
) -> Unit {
  self.vector.set(self.index, value)
}

///|
#alias("_[_]=_")
pub fn[T : PackedValue] PackedVectorIterator::set_at(
  self : PackedVectorIterator[T],
  offset : PackedVectorDifference,
  value : T,
) -> Unit {
  self.advance(offset).set(value)
}

///|
pub fn[T : PackedValue] PackedVectorIterator::next(
  self : PackedVectorIterator[T],
) -> PackedVectorIterator[T] {
  { ..self, index: self.index + 1, }
}

///|
pub fn[T : PackedValue] PackedVectorIterator::previous(
  self : PackedVectorIterator[T],
) -> PackedVectorIterator[T] {
  { ..self, index: self.index - 1, }
}

///|
pub fn[T : PackedValue] PackedVectorIterator::advance(
  self : PackedVectorIterator[T],
  offset : Int32,
) -> PackedVectorIterator[T] {
  { ..self, index: self.index + offset, }
}

///|
pub fn[T : PackedValue] PackedVectorIterator::difference(
  self : PackedVectorIterator[T],
  other : PackedVectorIterator[T],
) -> Int32 {
  self.index - other.index
}

///|
pub struct PackedVectorReverseIterator[T] {
  priv vector : PackedVector[T]
  priv index : Int32
}

///|
pub fn[T : PackedValue] PackedVector::rbegin(
  self : PackedVector[T],
) -> PackedVectorReverseIterator[T] {
  { vector: self, index: self.element_count - 1, }
}

///|
pub fn[T : PackedValue] PackedVector::rend(
  self : PackedVector[T],
) -> PackedVectorReverseIterator[T] {
  { vector: self, index: -1, }
}

///|
pub fn[T : PackedValue] PackedVectorReverseIterator::value(
  self : PackedVectorReverseIterator[T],
) -> T {
  self.vector.get(self.index)
}

///|
pub fn[T] PackedVectorReverseIterator::advance(
  self : PackedVectorReverseIterator[T],
  offset : PackedVectorDifference,
) -> PackedVectorReverseIterator[T] {
  { ..self, index: self.index - offset, }
}

///|
#alias("_[_]")
pub fn[T : PackedValue] PackedVectorReverseIterator::get(
  self : PackedVectorReverseIterator[T],
  offset : PackedVectorDifference,
) -> T {
  self.advance(offset).value()
}

///|
pub fn[T] PackedVectorReverseIterator::reference(
  self : PackedVectorReverseIterator[T],
  offset~ : PackedVectorDifference = 0,
) -> PackedVectorReference[T] {
  self.vector.reference(self.index - offset)
}

///|
pub fn[T : PackedValue] PackedVectorReverseIterator::set(
  self : PackedVectorReverseIterator[T],
  value : T,
) -> Unit {
  self.reference().set(value)
}

///|
#alias("_[_]=_")
pub fn[T : PackedValue] PackedVectorReverseIterator::set_at(
  self : PackedVectorReverseIterator[T],
  offset : PackedVectorDifference,
  value : T,
) -> Unit {
  self.advance(offset).set(value)
}

///|
pub fn[T : PackedValue] PackedVectorReverseIterator::next(
  self : PackedVectorReverseIterator[T],
) -> PackedVectorReverseIterator[T] {
  { ..self, index: self.index - 1, }
}

///|
pub fn[T : PackedValue] PackedVectorReverseIterator::previous(
  self : PackedVectorReverseIterator[T],
) -> PackedVectorReverseIterator[T] {
  { ..self, index: self.index + 1, }
}

///|
pub fn[T : PackedValue] PackedVectorReverseIterator::difference(
  self : PackedVectorReverseIterator[T],
  other : PackedVectorReverseIterator[T],
) -> Int32 {
  other.index - self.index
}

///|
pub impl[T] Eq for PackedVectorReverseIterator[T] with fn equal(self, other) {
  self.index == other.index
}

///|
pub impl[T] Compare for PackedVectorReverseIterator[T] with fn compare(
  self,
  other,
) {
  other.index.compare(self.index)
}

///|
fn get_lower_half_value(word : UInt64, mask : UInt64, offset : Int32) -> UInt64 {
  (word & mask) >> offset
}

///|
fn get_upper_half_value(word : UInt64, mask : UInt64, offset : Int32) -> UInt64 {
  (word & mask) << offset
}

///|
fn set_lower_value(
  word : UInt64,
  mask : UInt64,
  offset : Int32,
  value : UInt64,
) -> UInt64 {
  (word & (mask ^ 0xffffffffffffffffUL)) | ((value << offset) & mask)
}

///|
fn set_upper_value(
  word : UInt64,
  mask : UInt64,
  offset : Int32,
  value : UInt64,
) -> UInt64 {
  (word & (mask ^ 0xffffffffffffffffUL)) | ((value >> offset) & mask)
}

///|
pub fn[T : PackedValue] PackedVector::write(
  self : PackedVector[T],
  writer : ArchiveWriter,
  name : String,
) -> Unit raise {
  let word_count = self.view_word_count.unwrap_or(self.words.length())
  (writer.write_words64)(name + "/number_of_elements.meta", [
    self.element_count.to_uint64(),
  ])
  writer.write_element_count(name + "/packed", word_count)
  (writer.write_words64)(
    name + "/packed",
    self.words[self.word_offset:self.word_offset + word_count],
  )
}

///|
pub fn[T : PackedValue] PackedVector::read(
  reader : ArchiveReader,
  name : String,
  width~ : Int32,
) -> PackedVector[T] raise {
  check_packed_width(width)
  let size = reader.read_element_count(name + "/number_of_elements")
  let word_count = reader.read_element_count(name + "/packed")
  if word_count < packed_value_word_count(width, size) {
    raise @base.exception("invalid packed vector word count")
  }
  let words = (reader.read_words64)(name + "/packed", word_count)
  { width, words, word_offset: 0, view_word_count: None, element_count: size, }
}
