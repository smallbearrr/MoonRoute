// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/suffix_table.hpp, src/extractor/suffix_table.cpp

///|
test "suffix lookup preserves input case" {
  let table = @model.SuffixTable(["main"])
  assert_true(table.isSuffix("main"))
  assert_false(table.isSuffix("MAIN"))
}
