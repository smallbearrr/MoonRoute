// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/node_based_graph_factory.cpp

///|
test "swapping packed node IDs exchanges sizes and elements" {
  let first = @model.PackedOSMIDs::new()
  first.push_back(@base.to_alias(101UL))
  first.push_back(@base.to_alias(102UL))
  let second = @model.PackedOSMIDs::new()
  second.push_back(@base.to_alias(201UL))

  first.swap(second)

  assert_eq(first.size(), 1)
  assert_eq(first[0].value(), 201UL)
  assert_eq(second.size(), 2)
  assert_eq(second[0].value(), 101UL)
  assert_eq(second[1].value(), 102UL)
}
