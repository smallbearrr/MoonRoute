// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection/have_identical_names.hpp, src/extractor/intersection/have_identical_names.cpp

///|
/// Two non-empty name IDs are equivalent when neither direction requires a name announcement.
pub fn have_identical_names(
  lhs : @base.StringViewID,
  rhs : @base.StringViewID,
  string_table : @model.StringTable,
  street_name_suffix_table : @model.SuffixTable,
) -> Bool {
  let non_empty = lhs != @base.EMPTY_STRINGVIEWID &&
    rhs != @base.EMPTY_STRINGVIEWID
  non_empty &&
  !@model.requires_name_announced_for_ids(
    lhs, rhs, string_table, street_name_suffix_table,
  ) &&
  !@model.requires_name_announced_for_ids(
    rhs, lhs, string_table, street_name_suffix_table,
  )
}
