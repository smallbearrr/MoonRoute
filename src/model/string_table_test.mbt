// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/string_table.cpp

///|
let string_table_names : ReadOnlyArray[String] = [
  "", "A", "check_name", "ccc", "dDDd", "E", "ff", "ggg", "hhhh", "I", "jj", "",
  "kkk", "llll", "M", "nn", "ooo", "pppp", "q", "r", "S", "T", "", "u", "V", "W",
  "X", "Y", "Z", "", "", "", "", "", "", "0", "",
]

///|
fn make_test_string_table(fill_all : Bool) -> StringTable raise @base.Exception {
  let bytes : Array[Byte] = []
  let offsets : Array[UInt32] = []
  for value in string_table_names {
    offsets.push(bytes.length().reinterpret_as_uint())
    bytes.append(@utf8.encode(value)[:].to_array())
    for suffix in ["_des", "_pro", "_ref", "_ext"] {
      offsets.push(bytes.length().reinterpret_as_uint())
      if fill_all {
        bytes.append(@utf8.encode(value + suffix)[:].to_array())
      }
    }
  }
  offsets.push(bytes.length().reinterpret_as_uint())
  StringTable::new(@ds.IndexedData::new(offsets, bytes))
}

///|
test "unit_tests/extractor/string_table.cpp::string_table/check_invalid_ids" {
  let table = StringTable::default() catch {
    _ => fail("default table construction failed")
  }
  assert_eq(table.get_name_for_id(@base.INVALID_STRINGVIEWID), "")
  assert_eq(table.get_ref_for_id(@base.INVALID_STRINGVIEWID), "")
  assert_eq(table.get_destinations_for_id(@base.INVALID_STRINGVIEWID), "")
  assert_eq(table.get_pronunciation_for_id(@base.INVALID_STRINGVIEWID), "")
  assert_eq(table.get_exits_for_id(@base.INVALID_STRINGVIEWID), "")
}

///|
test "unit_tests/extractor/string_table.cpp::string_table/check_string_table_fill" {
  let table = make_test_string_table(true) catch {
    _ => fail("table construction failed")
  }
  for index, value in string_table_names {
    let id = (5 * index).reinterpret_as_uint()
    assert_eq(table.get_name_for_id(id), value)
    assert_eq(table.get_ref_for_id(id), value + "_ref")
    assert_eq(table.get_destinations_for_id(id), value + "_des")
    assert_eq(table.get_pronunciation_for_id(id), value + "_pro")
    assert_eq(table.get_exits_for_id(id), value + "_ext")
  }
}

///|
test "unit_tests/extractor/string_table.cpp::string_table/check_string_table_nofill" {
  let table = make_test_string_table(false) catch {
    _ => fail("table construction failed")
  }
  for index, value in string_table_names {
    let id = (5 * index).reinterpret_as_uint()
    assert_eq(table.get_name_for_id(id), value)
    assert_eq(table.get_ref_for_id(id), "")
    assert_eq(table.get_destinations_for_id(id), "")
    assert_eq(table.get_pronunciation_for_id(id), "")
    assert_eq(table.get_exits_for_id(id), "")
  }
}
