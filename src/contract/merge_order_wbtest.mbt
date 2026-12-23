// MoonRoute infrastructure, no OSRM source.

///|
fn old_edge_precedes(
  lhs : @ch_data.QueryEdge,
  rhs : @ch_data.QueryEdge,
) -> Bool {
  if lhs.source != rhs.source {
    return lhs.source < rhs.source
  }
  if lhs.target != rhs.target {
    return lhs.target < rhs.target
  }
  if lhs.data.shortcut != rhs.data.shortcut {
    return lhs.data.shortcut < rhs.data.shortcut
  }
  if lhs.data.turn_id != rhs.data.turn_id {
    return lhs.data.turn_id < rhs.data.turn_id
  }
  if lhs.data.weight != rhs.data.weight {
    return lhs.data.weight < rhs.data.weight
  }
  if lhs.data.duration != rhs.data.duration {
    return lhs.data.duration < rhs.data.duration
  }
  if lhs.data.forward != rhs.data.forward {
    return lhs.data.forward < rhs.data.forward
  }
  lhs.data.backward < rhs.data.backward
}

///|
fn old_edges_merge_equal(
  lhs : @ch_data.QueryEdge,
  rhs : @ch_data.QueryEdge,
) -> Bool {
  !old_edge_precedes(lhs, rhs) && !old_edge_precedes(rhs, lhs)
}

///|
fn old_merge(
  self : ContractedEdgeContainer,
  new_edges : Array[@ch_data.QueryEdge],
) -> Unit {
  let flag = (1U << self.index).to_byte()
  self.index += 1

  let kept_edges : Array[@ch_data.QueryEdge] = []
  let mut old_index = 0
  for edge in new_edges {
    while old_index < self.edges.length() &&
          old_edge_precedes(self.edges[old_index], edge) {
      old_index += 1
    }
    if old_index < self.edges.length() &&
      old_edges_merge_equal(edge, self.edges[old_index]) {
      self.flags[old_index] = self.flags[old_index] | flag
    } else {
      kept_edges.push(edge)
    }
  }

  let ordered : Array[(@ch_data.QueryEdge, Byte)] = []
  for edge_index in 0..<self.edges.length() {
    ordered.push((self.edges[edge_index], self.flags[edge_index]))
  }
  for edge in kept_edges {
    ordered.push((edge, flag))
  }
  ordered.sort_by((lhs, rhs) => {
    if old_edge_precedes(lhs.0, rhs.0) {
      -1
    } else if old_edge_precedes(rhs.0, lhs.0) {
      1
    } else {
      0
    }
  })
  self.edges = []
  self.flags = []
  for (edge, edge_flags) in ordered {
    self.edges.push(edge)
    self.flags.push(edge_flags)
  }
}

///|
fn merge_fixture_edge(key : UInt32, bits : UInt32) -> @ch_data.QueryEdge {
  @ch_data.QueryEdge::new(
    key / 128U,
    key / 32U % 4U,
    @ch_data.EdgeData::new(
      key / 8U % 2U,
      key / 16U % 2U == 1U,
      @base.to_alias((key % 2U).reinterpret_as_int() - 1),
      @base.to_alias((key / 2U % 2U).reinterpret_as_int()),
      @base.to_alias(Float::reinterpret_from_uint(bits)),
      key / 4U % 2U == 1U,
      key / 64U % 2U == 1U,
    ),
  )
}

///|
test "compact merge preserves the previous sort ties and object references" {
  let bits = [0U, 0x80000000U, 1U, 0x7f7fffffU, 0xff7fffffU, 0x7f800000U]
  let initial = Array::makei(4096, i => {
    merge_fixture_edge((i / 8).reinterpret_as_uint(), bits[i % bits.length()])
  })
  initial.sort_by((a, b) => {
    if old_edge_precedes(a, b) {
      -1
    } else if old_edge_precedes(b, a) {
      1
    } else {
      0
    }
  })
  let mut seed = 0xca51293eU
  let partial = Array::makei(1536, i => {
    seed = seed * 1664525U + 1013904223U
    merge_fixture_edge((seed >> 12) % 768U, bits[i % bits.length()])
  })
  let reversed = Array::makei(initial.length(), i => {
    initial[initial.length() - 1 - i]
  })
  let actual = ContractedEdgeContainer::new()
  let expected = ContractedEdgeContainer::new()
  actual.insert(initial)
  expected.insert(initial)
  for filter in 0..<6 {
    let mask = Array::makei(32, node => (node + filter) % 4 != 0)
    actual.filter(mask, filter)
    expected.filter(mask, filter)
  }
  for incoming in [[], initial, partial, partial, reversed, []] {
    let previous_flags = actual.flags
    let reference_flags = expected.flags
    old_merge(expected, incoming)
    actual.merge(incoming)
    assert_eq(actual.index, expected.index)
    assert_eq(previous_flags, reference_flags)
    assert_eq(actual.flags, expected.flags)
    assert_eq(actual.make_edge_filters(), expected.make_edge_filters())
    assert_eq(actual.edges.length(), expected.edges.length())
    for index, edge in actual.edges {
      assert_true(physical_equal(edge, expected.edges[index]))
      assert_eq(
        edge.data.distance.value().reinterpret_as_uint(),
        expected.edges[index].data.distance.value().reinterpret_as_uint(),
      )
    }
  }
  let edge = actual.edges[0]
  edge.data.distance = @base.to_alias(Float::reinterpret_from_uint(0x80000000U))
  assert_eq(
    expected.edges[0].data.distance.value().reinterpret_as_uint(),
    0x80000000U,
  )
}
