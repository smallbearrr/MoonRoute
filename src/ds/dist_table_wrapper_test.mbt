// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/dist_table_wrapper.hpp

///|
test "distance table iterators measure forward ranges" {
  let table = @ds.DistTableWrapper::new([10, 20], 1)
  assert_eq(table.begin().distance(table.end()), 2)
  assert_eq(table.end().distance(table.begin()), -2)
  assert_eq(table.const_begin().distance(table.const_end()), 2)
  assert_eq(table.const_end().distance(table.const_begin()), -2)
}
