// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/guidance/name_announcements.hpp

///|
fn common_substring_bytes(lhs : Bytes, rhs : Bytes) -> BytesView {
  let mut previous = FixedArray::make(rhs.length(), 0)
  let mut current = FixedArray::make(rhs.length(), 0)
  let mut best = 0
  let mut best_end = 0
  for i in 0..<lhs.length() {
    for j in 0..<rhs.length() {
      if lhs[i] == rhs[j] {
        current[j] = if j == 0 { 1 } else { previous[j - 1] + 1 }
        if current[j] > best {
          best = current[j]
          best_end = i + 1
        }
      }
    }
    // Cells without a match keep their value when the row is reused.
    let row = previous
    previous = current
    current = row
  }
  lhs[best_end - best:best_end]
}

///|
pub fn longest_common_substring(lhs : String, rhs : String) -> String {
  @utf8.decode_lossy(
    common_substring_bytes(@utf8.encode(lhs), @utf8.encode(rhs)),
  )
}

///|
fn trim_lower(value : BytesView) -> String {
  let mut first = 0
  let mut last = value.length()
  while first < last && value[first] == b' ' {
    first += 1
  }
  if first == last {
    return @utf8.decode_lossy(value)
  }
  while value[last - 1] == b' ' {
    last -= 1
  }
  let lowered = Array::makei(last - first, index => {
    let byte = value[first + index]
    if byte >= b'A' && byte <= b'Z' {
      byte + b'\x20'
    } else {
      byte
    }
  })
  @utf8.decode_lossy(Bytes::from_array(lowered)[:])
}

///|
pub fn decompose(
  lhs : String,
  rhs : String,
) -> (String, String, String, String) {
  let lhs = @utf8.encode(lhs)
  let rhs = @utf8.encode(rhs)
  let common = common_substring_bytes(lhs, rhs)
  if common.is_empty() {
    return (trim_lower(lhs[:]), trim_lower(rhs[:]), "", "")
  }
  let lhs_start = lhs.find(common).unwrap()
  let (rhs_prefix, rhs_suffix) = match rhs.find(common) {
    Some(index) => (rhs[:index], rhs[index + common.length():])
    // A retained cell can select bytes that have no contiguous match on the right.
    None => (rhs[:], rhs[(common.length() - 1).min(rhs.length()):])
  }
  (
    trim_lower(lhs[:lhs_start]),
    trim_lower(lhs[lhs_start + common.length():]),
    trim_lower(rhs_prefix),
    trim_lower(rhs_suffix),
  )
}

///|
pub fn requires_name_announced(
  from_name : String,
  from_ref : String,
  from_pronunciation : String,
  from_exits : String,
  to_name : String,
  to_ref : String,
  to_pronunciation : String,
  to_exits : String,
  suffix_table? : SuffixTable,
) -> Bool {
  if from_name.is_empty() &&
    from_ref.is_empty() &&
    !(to_name.is_empty() && to_ref.is_empty()) {
    return true
  }
  let names_are_empty = from_name.is_empty() && to_name.is_empty()
  let name_is_contained = from_name.has_prefix(to_name[:]) ||
    to_name.has_prefix(from_name[:])
  let (from_prefix, from_suffix, to_prefix, to_suffix) = decompose(
    from_name, to_name,
  )
  let check_suffix = (part : String) => {
    if part.is_empty() {
      true
    } else {
      match suffix_table {
        Some(table) => table.isSuffix(part)
        None => false
      }
    }
  }
  let suffix_change = check_suffix(from_prefix) &&
    check_suffix(from_suffix) &&
    check_suffix(to_prefix) &&
    check_suffix(to_suffix)
  let names_are_equal = from_name == to_name ||
    name_is_contained ||
    suffix_change
  let name_is_removed = !from_name.is_empty() && to_name.is_empty()
  let refs_are_empty = from_ref.is_empty() && to_ref.is_empty()
  let ref_is_contained = from_ref.is_empty() ||
    to_ref.is_empty() ||
    from_ref.find(to_ref[:]) is Some(_) ||
    to_ref.find(from_ref[:]) is Some(_)
  let ref_is_removed = !from_ref.is_empty() && to_ref.is_empty()
  let obvious_change = (names_are_empty && refs_are_empty) ||
    (names_are_equal && ref_is_contained) ||
    (names_are_equal && refs_are_empty) ||
    (ref_is_contained && name_is_removed) ||
    (names_are_equal && ref_is_removed) ||
    suffix_change
  let needs_announce = (
      from_name.is_empty() &&
      !from_ref.is_empty() &&
      !to_name.is_empty() &&
      to_ref.is_empty()
    ) ||
    (
      !from_name.is_empty() &&
      from_ref.is_empty() &&
      to_name.is_empty() &&
      !to_ref.is_empty()
    ) ||
    (names_are_empty && !ref_is_contained)
  let exits_change = from_exits != to_exits
  let loses_exit = names_are_equal &&
    !from_exits.is_empty() &&
    to_exits.is_empty()
  !obvious_change ||
  needs_announce ||
  from_pronunciation != to_pronunciation ||
  (exits_change && !loses_exit)
}

///|
pub fn requires_name_announced_for_ids(
  from_name_id : @base.StringViewID,
  to_name_id : @base.StringViewID,
  string_table : StringTable,
  suffix_table : SuffixTable,
) -> Bool {
  if from_name_id == to_name_id {
    return false
  }
  if string_table.same_string(from_name_id, to_name_id, 0U) &&
    string_table.same_string(from_name_id, to_name_id, 1U) &&
    string_table.same_string(from_name_id, to_name_id, 3U) &&
    string_table.same_string(from_name_id, to_name_id, 2U) &&
    string_table.same_string(from_name_id, to_name_id, 4U) {
    return false
  }
  requires_name_announced(
    string_table.get_name_for_id(from_name_id),
    string_table.get_ref_for_id(from_name_id),
    string_table.get_pronunciation_for_id(from_name_id),
    string_table.get_exits_for_id(from_name_id),
    string_table.get_name_for_id(to_name_id),
    string_table.get_ref_for_id(to_name_id),
    string_table.get_pronunciation_for_id(to_name_id),
    string_table.get_exits_for_id(to_name_id),
    suffix_table~,
  )
}

///|
test "name announcement ids compare equal byte views before decoding" {
  let bytes = @utf8.encode("MainAquiet42xMainAquiet42x")[:].to_array()
  let offsets = [0U, 4U, 5U, 10U, 12U, 13U, 17U, 18U, 23U, 25U, 26U]
  let table = StringTable::new(@ds.IndexedData::new(offsets, bytes))
  let suffixes = SuffixTable::SuffixTable([])
  assert_false(requires_name_announced_for_ids(0U, 5U, table, suffixes))
}

///|
test "name announcement ids retain reference changes" {
  let bytes = @utf8.encode("MainAquiet42xMainAquiet42xMainAquiet43x")[:].to_array()
  let offsets = [
    0U, 4U, 5U, 10U, 12U, 13U, 17U, 18U, 23U, 25U, 26U, 30U, 31U, 36U, 38U, 39U,
  ]
  let table = StringTable::new(@ds.IndexedData::new(offsets, bytes))
  let suffixes = SuffixTable::SuffixTable([])
  assert_eq(table.get_name_for_id(0U), "Main")
  assert_eq(table.get_name_for_id(10U), "Main")
  assert_eq(table.get_ref_for_id(0U), "42")
  assert_eq(table.get_ref_for_id(10U), "43")
  assert_eq(
    requires_name_announced_for_ids(0U, 10U, table, suffixes),
    requires_name_announced(
      table.get_name_for_id(0U),
      table.get_ref_for_id(0U),
      table.get_pronunciation_for_id(0U),
      table.get_exits_for_id(0U),
      table.get_name_for_id(10U),
      table.get_ref_for_id(10U),
      table.get_pronunciation_for_id(10U),
      table.get_exits_for_id(10U),
      suffix_table=suffixes,
    ),
  )
}
