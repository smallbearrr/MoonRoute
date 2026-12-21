// MoonRoute infrastructure, no OSRM source.

///|
// A bidirectional ring with two overlay levels. Each cell connects its
// first and last nodes in both directions, with the same cost as walking.
fn mld_ring_blocks(size : Int32) -> Array[(String, UInt64, Bytes)] {
  let levels = FixedArray::make(272, b'\x00')
  levels.unsafe_write_uint32_le(0, 3U)
  levels[5] = 8
  levels.unsafe_write_uint64_le(24, 255UL)
  levels.unsafe_write_uint64_le(32, 65280UL)
  for bit in 0..<16 {
    levels[144 + bit] = if bit < 8 { 1 } else { 2 }
  }
  let partition = Array::makei(size + 1, i => {
    (i / 5 + ((i / 25) << 8)).to_uint64()
  })
  let boundary : Array[UInt32] = []
  let costs : Array[Int32] = []
  let cells = FixedArray::make((size / 5 + size / 25) * 32, b'\x00')
  for width in [5, 25] {
    for cell in 0..<(size / width) {
      let offset = boundary.length() / 2 * 32
      cells.unsafe_write_uint64_le(offset, costs.length().to_uint64())
      cells.unsafe_write_uint64_le(offset + 8, boundary.length().to_uint64())
      cells.unsafe_write_uint64_le(offset + 16, boundary.length().to_uint64())
      cells.unsafe_write_uint32_le(offset + 24, 2U)
      cells.unsafe_write_uint32_le(offset + 28, 2U)
      boundary.push((cell * width).reinterpret_as_uint())
      boundary.push(((cell + 1) * width - 1).reinterpret_as_uint())
      costs.append([0, 10 * (width - 1), 10 * (width - 1), 0])
    }
  }
  let edges : Array[UInt32] = []
  let offsets : Array[Byte] = []
  for i in 0..<size {
    let prev = (i + size - 1) % size
    let next = (i + 1) % size
    // Internal edges precede border edges. Turn 2 has zero penalties.
    let (a, b) = if i % 5 == 0 { (next, prev) } else { (prev, next) }
    edges.append([a.reinterpret_as_uint(), 2U, b.reinterpret_as_uint(), 2U])
    offsets.push(0)
    for width in [5, 25] {
      offsets.push(if i % width == 0 || i % width == width - 1 { 1 } else { 2 })
    }
  }
  offsets.push(3)
  let directed = Bytes::make((2 * size + 63) / 64 * 8, 255)
  let edge_count = (2 * size).to_uint64()
  let cell_count = (size / 5 + size / 25).to_uint64()
  [
    mld_table_test_block("/mld/connectivity_checksum", [0U]),
    ("/mld/multilevelpartition/level_data", 1UL, Bytes::from_array(levels[:])),
    mld_table_test_block("/mld/multilevelpartition/partition", partition),
    ("/mld/multilevelpartition/cell_to_children", 0UL, b""),
    mld_table_test_block("/mld/cellstorage/source_boundary", boundary),
    mld_table_test_block("/mld/cellstorage/destination_boundary", boundary),
    ("/mld/cellstorage/cells", cell_count, Bytes::from_array(cells[:])),
    mld_table_test_block("/mld/cellstorage/level_to_cell_offset", [
      0UL,
      (size / 5).to_uint64(),
      cell_count,
    ]),
    mld_table_test_block("/mld/metrics/duration/exclude/0/weights", costs),
    mld_table_test_block("/mld/metrics/duration/exclude/0/durations", costs),
    mld_table_test_block(
      "/mld/metrics/duration/exclude/0/distances",
      costs.map(cost => Float::from_int(cost) / 4.0F),
    ),
    mld_table_test_block(
      "/mld/multilevelgraph/node_array",
      Array::makei(size + 1, i => (2 * i).reinterpret_as_uint()),
    ),
    (
      "/mld/multilevelgraph/edge_array",
      edge_count,
      @io.Bytewise::to_bytes(edges),
    ),
    mld_table_test_block("/mld/multilevelgraph/node_to_edge_offset", offsets),
    mld_table_test_block(
      "/mld/multilevelgraph/node_weights",
      Array::make(size, 10),
    ),
    mld_table_test_block(
      "/mld/multilevelgraph/node_durations",
      Array::make(size, 10),
    ),
    mld_table_test_block(
      "/mld/multilevelgraph/node_distances",
      Array::make(size, 2.5F),
    ),
    ("/mld/multilevelgraph/is_forward_edge", edge_count, directed),
    ("/mld/multilevelgraph/is_backward_edge", edge_count, directed),
  ]
}

///|
fn ring_phantom(
  node : @base.NodeID,
  reverse~ : Bool = false,
) -> @engine_types.PhantomNode {
  let phantom = @engine_types.PhantomNode::new()
  if reverse {
    phantom.reverse_segment_id = @base.SegmentID::new(node, true)
    phantom.is_valid_reverse_source = true
    phantom.is_valid_reverse_target = true
    phantom.reverse_weight = @base.to_alias(0)
    phantom.reverse_duration = @base.to_alias(0)
    phantom.reverse_distance = @base.to_alias(0.0F)
  } else {
    phantom.forward_segment_id = @base.SegmentID::new(node, true)
    phantom.is_valid_forward_source = true
    phantom.is_valid_forward_target = true
    phantom.forward_weight = @base.to_alias(0)
    phantom.forward_duration = @base.to_alias(0)
    phantom.forward_distance = @base.to_alias(0.0F)
  }
  phantom
}

///|
test "MLD ring table agrees with shortest distances in both directions" {
  for size in [100, 1000] {
    let facade = mld_table_test_facade(ring_size=size)
    let candidates = Array::makei(100, i => {
      [ring_phantom((i * size / 100).reinterpret_as_uint())]
    })
    let all = Array::makei(100, i => i)
    let repeated_targets = Array::makei(12, i => i % 2)
    // Mix forward-only and reverse-only segments, without a direct match.
    let mixed = Array::makei(100, i => {
      [ring_phantom((i * size / 100).reinterpret_as_uint(), reverse=i % 2 == 1)]
    })
    for
      (sources, targets) in [([37], repeated_targets), (repeated_targets, [37])] {
      compare_mld_table("mixed ring \{size}", facade, mixed, sources, targets)
    }
    for
      (sources, targets) in [
        (all, all),
        ([0], all),
        (all, [0]),
        ([0], repeated_targets),
        (repeated_targets, [0]),
        ([98, 13, 98], [5, 82]),
      ] {
      let engine = @engine_types.MLDSearchEngineData::new()
      let (durations, distances) = many_to_many_search_mld(
        engine, facade, candidates, sources, targets, true,
      )
      for row, source in sources {
        for col, target in targets {
          let index = row * targets.length() + col
          let delta = (source - target).abs()
          let steps = delta.min(100 - delta) * size / 100
          assert_eq(durations[index].value(), steps * 10)
          assert_eq(
            distances[index].value().reinterpret_as_uint(),
            (Float::from_int(steps) * 2.5F).reinterpret_as_uint(),
          )
        }
      }
      compare_mld_table("ring \{size}", facade, candidates, sources, targets)
      let heap = engine.many_to_many_heap.unwrap()
      assert_eq(heap.nodes.capacity(), heap.data.capacity())
      println(
        "MLD heap \{size} \{sources.length()}x\{targets.length()} occupancy=\{heap.occupancy()} live=\{heap.size()} capacity=\{heap.nodes.capacity()}",
      )
    }
    let repeated_result = many_to_many_search_mld(
      @engine_types.MLDSearchEngineData::new(),
      facade,
      candidates,
      [0],
      repeated_targets,
      true,
    )
    for col, target in repeated_targets {
      let steps = target * size / 100
      assert_eq(repeated_result.0[col].value(), steps * 10)
      assert_eq(
        repeated_result.1[col].value().reinterpret_as_uint(),
        (Float::from_int(steps) * 2.5F).reinterpret_as_uint(),
      )
    }
  }
}
