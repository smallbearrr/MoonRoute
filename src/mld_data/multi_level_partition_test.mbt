// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/multi_level_partition.hpp, unit_tests/partitioner/multi_level_partition.cpp

///|
fn make_partition_view(
  partition : Array[@base.CellID],
) -> ArrayView[@base.CellID] {
  partition[:]
}

///|
fn assert_equal_cell(
  mlp : @mld_data.MultiLevelPartition,
  level : Byte,
  left : UInt32,
  right : UInt32,
) -> Unit raise {
  assert_eq(mlp.get_cell(level, left), mlp.get_cell(level, right))
}

///|
test "unit_tests/partitioner/multi_level_partition.cpp::multi_level_partition_tests/mlp_one" {
  let l1 : Array[@base.CellID] = [4, 4, 2, 2, 1, 1, 3, 3, 2, 2, 5, 5]
  let partitions = [make_partition_view(l1)]
  let counts : Array[UInt32] = [6]
  let mlp = @mld_data.MultiLevelPartition::from_partitions(
    partitions[:],
    counts[:],
  )
  assert_equal_cell(mlp, 1, 0, 1)
  assert_equal_cell(mlp, 1, 2, 3)
  assert_equal_cell(mlp, 1, 4, 5)
  assert_equal_cell(mlp, 1, 6, 7)
  assert_equal_cell(mlp, 1, 8, 9)
  assert_equal_cell(mlp, 1, 10, 11)
}

///|
test "unit_tests/partitioner/multi_level_partition.cpp::multi_level_partition_tests/mlp_shuffled" {
  let l1 : Array[@base.CellID] = [4, 4, 2, 2, 1, 1, 3, 3, 2, 2, 5, 5]
  let l2 : Array[@base.CellID] = [3, 3, 3, 3, 1, 1, 1, 1, 2, 2, 0, 0]
  let l3 : Array[@base.CellID] = [0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1]
  let l4 : Array[@base.CellID] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  let partitions = [
    make_partition_view(l1),
    make_partition_view(l2),
    make_partition_view(l3),
    make_partition_view(l4),
  ]
  let counts : Array[UInt32] = [6, 4, 2, 1]
  let mlp = @mld_data.MultiLevelPartition::from_partitions(
    partitions[:],
    counts[:],
  )
  assert_eq(mlp.get_number_of_levels(), 5)
  assert_eq(mlp.get_number_of_cells(1), 6U)
  assert_eq(mlp.get_number_of_cells(2), 4U)
  assert_eq(mlp.get_number_of_cells(3), 2U)
  assert_eq(mlp.get_number_of_cells(4), 1U)

  for
    (left, right) in [
      (0U, 1U),
      (2U, 3U),
      (4U, 5U),
      (6U, 7U),
      (8U, 9U),
      (10U, 11U),
    ] {
    assert_equal_cell(mlp, 1, left, right)
  }
  for
    (left, right) in [
      (0U, 1U),
      (0U, 2U),
      (0U, 3U),
      (4U, 5U),
      (4U, 6U),
      (4U, 7U),
      (8U, 9U),
      (10U, 11U),
    ] {
    assert_equal_cell(mlp, 2, left, right)
  }
  for
    (left, right) in [
      (0U, 1U),
      (0U, 2U),
      (0U, 3U),
      (4U, 5U),
      (4U, 6U),
      (4U, 7U),
      (4U, 8U),
      (4U, 9U),
      (4U, 10U),
      (4U, 11U),
    ] {
    assert_equal_cell(mlp, 3, left, right)
  }
  for node in 1U..<12U {
    assert_equal_cell(mlp, 4, 0, node)
  }
}

///|
test "unit_tests/partitioner/multi_level_partition.cpp::multi_level_partition_tests/mlp_sorted" {
  let l1 : Array[@base.CellID] = [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5]
  let l2 : Array[@base.CellID] = [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3]
  let l3 : Array[@base.CellID] = [0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1]
  let l4 : Array[@base.CellID] = Array::make(12, 0U)
  let partitions = [
    make_partition_view(l1),
    make_partition_view(l2),
    make_partition_view(l3),
    make_partition_view(l4),
  ]
  let counts : Array[UInt32] = [6, 4, 2, 1]
  let mlp = @mld_data.MultiLevelPartition::from_partitions(
    partitions[:],
    counts[:],
  )
  assert_eq(mlp.get_number_of_cells(1), 6U)
  assert_eq(mlp.get_number_of_cells(2), 4U)
  assert_eq(mlp.get_number_of_cells(3), 2U)
  assert_eq(mlp.get_number_of_cells(4), 1U)

  for node in 0..<12 {
    assert_eq(mlp.get_cell(1, node.reinterpret_as_uint()), l1[node])
    assert_eq(mlp.get_cell(2, node.reinterpret_as_uint()), l2[node])
    assert_eq(mlp.get_cell(3, node.reinterpret_as_uint()), l3[node])
    assert_eq(mlp.get_cell(4, node.reinterpret_as_uint()), l4[node])
  }

  assert_eq(mlp.get_highest_different_level(0, 1), 0)
  assert_eq(mlp.get_highest_different_level(0, 2), 1)
  assert_eq(mlp.get_highest_different_level(0, 4), 3)
  assert_eq(mlp.get_highest_different_level(7, 8), 2)

  for
    (cell, begin, end) in [
      (0U, 0U, 2U),
      (1U, 2U, 4U),
      (2U, 4U, 5U),
      (3U, 5U, 6U),
    ] {
    assert_eq(mlp.begin_children(2, cell), begin)
    assert_eq(mlp.end_children(2, cell), end)
  }
  for (cell, begin, end) in [(0U, 0U, 1U), (1U, 1U, 4U)] {
    assert_eq(mlp.begin_children(3, cell), begin)
    assert_eq(mlp.end_children(3, cell), end)
  }
  assert_eq(mlp.begin_children(4, 0), 0U)
  assert_eq(mlp.end_children(4, 0), 2U)
}

///|
test "unit_tests/partitioner/multi_level_partition.cpp::multi_level_partition_tests/large_cell_number" {
  let num_nodes = 256
  let num_levels = 9
  let levels = Array::makei(num_levels, _ => Array::make(num_nodes, 0U))
  let counts = Array::make(num_levels, 0U)
  counts[0] = num_nodes.reinterpret_as_uint()
  for node in 0..<num_nodes {
    levels[0][node] = node.reinterpret_as_uint()
  }
  for level in 1..<num_levels {
    counts[level] = counts[level - 1] / 2U
    for node in 0..<num_nodes {
      levels[level][node] = levels[level - 1][node] / 2U
    }
  }
  let views = levels.map(make_partition_view)
  let mlp = @mld_data.MultiLevelPartition::from_partitions(views[:], counts[:])
  for level in 1..<=num_levels {
    assert_eq(
      mlp.get_number_of_cells(level.to_byte()),
      (num_nodes >> (level - 1)).reinterpret_as_uint(),
    )
    for node in 0..<num_nodes {
      assert_eq(
        mlp.get_cell(level.to_byte(), node.reinterpret_as_uint()),
        levels[level - 1][node],
      )
    }
  }
  for first in 0..<num_nodes {
    for second in (first + 1)..<num_nodes {
      assert_eq(
        mlp.get_highest_different_level(
          first.reinterpret_as_uint(),
          second.reinterpret_as_uint(),
        ),
        (1 + @base.msb(first.to_uint64() ^ second.to_uint64())).to_byte(),
      )
    }
  }
  for level in 2..<=num_levels {
    for cell in 0..<counts[level - 1].reinterpret_as_int() {
      assert_eq(
        mlp.begin_children(level.to_byte(), cell.reinterpret_as_uint()),
        (2 * cell).reinterpret_as_uint(),
      )
      assert_eq(
        mlp.end_children(level.to_byte(), cell.reinterpret_as_uint()),
        (2 * (cell + 1)).reinterpret_as_uint(),
      )
    }
  }
}

///|
test "unit_tests/partitioner/multi_level_partition.cpp::multi_level_partition_tests/cell_64_bits" {
  let level_cells : Array[UInt32] = [2458529, 258451, 16310, 534]
  let levels = Array::makei(level_cells.length(), level => {
    let limit = level_cells[level]
    Array::makei(2458529, node => {
      let value = node.reinterpret_as_uint()
      if value < limit - 1U {
        value
      } else {
        limit - 1U
      }
    })
  })
  let views = levels.map(make_partition_view)
  let mlp = @mld_data.MultiLevelPartition::from_partitions(
    views[:],
    level_cells[:],
  )
  for level in 0..<level_cells.length() {
    assert_eq(
      mlp.get_number_of_cells((level + 1).to_byte()),
      level_cells[level],
    )
  }
}

///|
test "unit_tests/partitioner/multi_level_partition.cpp::multi_level_partition_tests/cell_overflow_bits" {
  let level_cells : Array[UInt32] = [4194304, 262144, 16384, 1024]
  let levels = Array::makei(level_cells.length(), level => {
    let limit = level_cells[level]
    Array::makei(4194304, node => {
      let value = node.reinterpret_as_uint()
      if value < limit - 1U {
        value
      } else {
        limit - 1U
      }
    })
  })
  let views = levels.map(make_partition_view)
  try {
    ignore(
      @mld_data.MultiLevelPartition::from_partitions(views[:], level_cells[:]),
    )
    fail("expected overflow to reject the packed partition")
  } catch {
    @base.Exception::Exception(_) => ()
    _ => fail("expected the partition width exception")
  }
}

///|
test "partition archives preserve level data and load into view storage" {
  let fine : Array[@base.CellID] = [0, 1]
  let coarse : Array[@base.CellID] = [0, 0]
  let source = @mld_data.MultiLevelPartition::from_partitions(
    [fine[:], coarse[:]],
    [2U, 1U],
  )
  let level_data : @mld_data.LevelData = {
    num_level: 0U,
    lidx_to_offset: Array::make(15, 0),
    lidx_to_mask: Array::make(15, 0UL),
    bit_to_level: Array::make(64, 0),
    lidx_to_children_offsets: Array::make(15, 0U),
  }
  let packed = [99UL, 99UL, 99UL, 99UL]
  let children = [99U, 99U, 99U]
  let backing = @base.VectorView::new(packed)
  let view = @mld_data.MultiLevelPartitionView::new(
    Some(level_data),
    backing,
    @base.VectorView::new(children),
  )

  let path = "multi_level_partition_view_test.tar"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = @io.TarFileWriter::new(path, @io.HasNoFingerprint)
  defer (writer.close() catch { _ => () })
  @mld_data.write(writer, "partition", source)
  writer.finish()

  let reader = @io.TarFileReader::new(path, @io.HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  assert_eq(reader.read_element_count64("partition/level_data"), 1UL)
  let level_bytes = reader.read_entry_bytes("partition/level_data")
  assert_eq(level_bytes.length(), 272)
  assert_eq(level_bytes[0:4], b"\x03\x00\x00\x00"[:])
  assert_eq(level_bytes[24:32], b"\x03\x00\x00\x00\x00\x00\x00\x00"[:])

  @mld_data.read(reader, "partition", view)
  assert_eq(backing.size(), 3)
  assert_eq(packed, [0UL, 1UL, 6UL, 99UL])
  assert_eq(children, [0U, 2U, 99U])
  assert_eq(level_data.num_level, 3U)
  assert_eq(view.get_number_of_cells(1), 2U)
  assert_eq(view.get_query_level(0, 0, 1), 1)
  assert_eq(view.end_children(2, 0), 2U)

  let owned = @mld_data.MultiLevelPartition::new()
  @mld_data.read(reader, "partition", owned)
  assert_eq(owned.get_cell(1, 1), 1U)
  assert_eq(owned.get_query_level(0, 1, 1), 0)
  assert_eq(owned.end_children(2, 0), 2U)
}
