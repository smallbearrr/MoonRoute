// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/class_data.hpp

///|
pub type ClassData = Byte

///|
pub const INVALID_CLASS_DATA : ClassData = 255

///|
pub const MAX_CLASS_INDEX : Byte = 6

///|
pub const MAX_EXCLUDABLE_CLASSES : Byte = 7

///|
pub fn isSubset(lhs : ClassData, rhs : ClassData) -> Bool {
  (lhs & rhs) == lhs
}

///|
pub fn getClassIndexes(data : ClassData) -> Array[Int32] {
  let values = []
  for index = 0; index < 8; index = index + 1 {
    if (data & (1 << index).to_byte()) != 0 {
      values.push(index)
    }
  }
  values
}

///|
pub fn getClassData(index : Int32) -> ClassData {
  if index < 0 || index > MAX_CLASS_INDEX.to_int() {
    abort("class index out of range")
  }
  (1 << index).to_byte()
}

///|
pub fn isValidClassName(name : String) -> Bool {
  for character in name {
    if !(character >= 'a' && character <= 'z') &&
      !(character >= 'A' && character <= 'Z') &&
      !(character >= '0' && character <= '9') {
      return false
    }
  }
  true
}
