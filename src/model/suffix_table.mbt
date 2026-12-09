// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/suffix_table.hpp, src/extractor/suffix_table.cpp

///|
pub struct SuffixTable {
  suffixes : Array[String]
}

///|
pub fn SuffixTable::SuffixTable(suffixes : Array[String]) -> SuffixTable {
  let normalized = Array::make(suffixes.length(), "")
  for index, suffix in suffixes {
    normalized[index] = suffix.to_lower()
  }
  { suffixes: normalized, }
}

///|
pub fn SuffixTable::isSuffix(
  self : SuffixTable,
  possible_suffix : String,
) -> Bool {
  for suffix in self.suffixes {
    if suffix == possible_suffix {
      return true
    }
  }
  false
}
