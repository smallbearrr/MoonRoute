// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/vector_view.cpp

///|
test "unit_tests/util/vector_view.cpp::vector_view_test/rw_short" {
  let num_elements = 1000
  let data : Array[UInt16] = Array::make(num_elements, (0 : UInt16))
  let view = @base.VectorView::new(data)
  let reference : Array[UInt16] = Array::make(num_elements, (0 : UInt16))
  for i in 0..<num_elements {
    let value = ((i * 251 + 17) % 65536).to_uint16()
    view[i] = value
    reference[i] = value
  }
  for i in 0..<num_elements {
    assert_eq(view[i], reference[i])
  }
  let first = view.begin()
  assert_true(first == view.begin())
  assert_eq(Compare::compare(first, view.end()), -1)
  assert_eq(first.difference(view.end()), -1000)
  first.set(65535U.to_uint16())
  assert_eq(view[0], 65535U.to_uint16())
  first.set_at(1, 1234U.to_uint16())
  assert_eq(view[1], 1234U.to_uint16())
  let reverse = view.rbegin()
  reverse.set(4321U.to_uint16())
  assert_eq(view[num_elements - 1], 4321U.to_uint16())
  reverse.set_at(1, 9876U.to_uint16())
  assert_eq(view[num_elements - 2], 9876U.to_uint16())
  assert_eq(view.cend().difference(view.cbegin()), num_elements)

  let offset_data : Array[UInt16] = [
    10U.to_uint16(),
    20U.to_uint16(),
    30U.to_uint16(),
    40U.to_uint16(),
  ]
  let offset_view = @base.VectorView::new(offset_data, offset=1, length=2)
  assert_eq(offset_view.data()[0], 20U.to_uint16())
  let captured = offset_view.begin()
  offset_view.swap(view)
  captured.set(21U.to_uint16())
  assert_eq(offset_data[1], 21U.to_uint16())
  offset_view.reset(offset_data, 2, 1)
  assert_eq(offset_view[0], 30U.to_uint16())
}

///|
test "unit_tests/util/vector_view.cpp::vector_view_test/rw_bool" {
  let num_elements = 1000
  let words : Array[UInt64] = Array::make((num_elements + 63) / 64, 0UL)
  let view = @base.PackedBoolVectorView::new(words, num_elements)
  let reference : Array[Bool] = Array::make(num_elements, false)
  for i in 0..<num_elements {
    let value = i % 3 != 0
    view[i] = value
    reference[i] = value
  }
  for i in 0..<num_elements {
    assert_eq(view[i].get(), reference[i])
  }
  let proxy = view[0]
  assert_true(proxy == view[0])
  proxy.set(false)
  assert_eq(view[0].get(), false)
}

///|
fn[V : @base.IsViewOrVector] require_view_or_vector(value : V) -> V {
  value
}

///|
test "IsViewOrVector accepts an owning vector and a view" {
  let vector = @base.Vector::new(data=[42])
  let view = vector.view()
  assert_eq(require_view_or_vector(vector)[0], 42)
  assert_eq(require_view_or_vector(view)[0], 42)
}

///|
test "reverse iterator difference follows reverse traversal" {
  let view = @base.VectorView::new([10, 20, 30, 40], offset=1, length=2)
  let first = view.rbegin()
  let last = view.rend()
  assert_eq(first.difference(last), -2)
  assert_eq(last.difference(first), 2)
  assert_eq(view.rbegin().next().difference(first), 1)
}

///|
test "vector view copy preserves its slice when the source is reset" {
  let data = [10, 20, 30]
  let source = @base.VectorView::new(data, offset=0, length=2)
  let copy = source.copy()

  source.reset(data, 1, 2)
  assert_eq(copy.size(), 2)
  assert_eq(copy[0], 10)
  assert_eq(copy[1], 20)

  source.reset_length(1)
  assert_eq(copy.size(), 2)
  assert_eq(copy[1], 20)
}

///|
test "vector view copy shares element writes" {
  let data = [10, 20]
  let source = @base.VectorView::new(data)
  let copy = source.copy()

  source[0] = 11
  assert_eq(copy[0], 11)
  copy[1] = 21
  assert_eq(source[1], 21)
}

///|
test "iterator movement preserves saved positions" {
  let view = @base.VectorView::new([10, 20, 30])
  let mut forward = view.begin()
  let saved_forward = forward
  forward = forward.next()
  assert_eq(forward.value(), 20)
  assert_eq(saved_forward.value(), 10)
  assert_eq(forward.previous().value(), 10)
  assert_eq(forward.advance(1).value(), 30)
  assert_eq(forward.value(), 20)
  forward.set(21)
  assert_eq(view[1], 21)

  let mut reverse = view.rbegin()
  let saved_reverse = reverse
  reverse = reverse.next()
  assert_eq(reverse.value(), 21)
  assert_eq(saved_reverse.value(), 30)
  assert_eq(reverse.previous().value(), 30)
  assert_eq(reverse.value(), 21)
  reverse.set(22)
  assert_eq(view[1], 22)

  let mut read_only = view.cbegin()
  let saved_read_only = read_only
  read_only = read_only.next()
  assert_eq(read_only.value(), 22)
  assert_eq(saved_read_only.value(), 10)
  assert_eq(read_only.previous().value(), 10)
  assert_eq(read_only.advance(1).value(), 30)
  assert_eq(read_only.value(), 22)
}
