// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/guidance/name_announcements.hpp

///|
test "name decomposition keeps the first longest match and trims suffixes" {
  assert_eq(@model.longest_common_substring("ab XX cd", "cd YY ab"), "ab")
  assert_eq(@model.longest_common_substring("abca", "aa"), "ca")
  assert_eq(
    @model.decompose("North Main", "South Main"),
    ("nor", "", "sou", ""),
  )
  assert_eq(@model.decompose("  A", "Z  "), ("", "a", "z", ""))
}

///|
test "name announcements honor suffix changes and preserve exit numbers" {
  let suffixes = @model.SuffixTable::SuffixTable(["North", "South"])
  assert_false(
    @model.requires_name_announced(
      "Main North",
      "A1",
      "",
      "",
      "Main South",
      "A1",
      "",
      "",
      suffix_table=suffixes,
    ),
  )
  assert_true(
    @model.requires_name_announced(
      "Main North", "A1", "", "", "Main South", "A1", "", "",
    ),
  )
  assert_false(
    @model.requires_name_announced("Main", "", "", "42", "Main", "", "", ""),
  )
  assert_true(
    @model.requires_name_announced("Main", "", "", "", "Main", "", "", "42"),
  )
}
