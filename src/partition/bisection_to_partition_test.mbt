// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/bisection_to_partition.cpp

///|
fn assert_partition_levels(
  partitions : Array[Partition],
  expected : Array[Partition],
) -> Unit raise {
  assert_eq(partitions.length(), expected.length())
  for index in 0..<expected.length() {
    assert_eq(partitions[index], expected[index])
  }
}

///|
fn expected_partition_levels(
  partitions : Array[Partition],
  cell_starts : Array[Array[Int32]],
) -> Array[Partition] {
  let expected : Array[Partition] = []
  for level, partition in partitions {
    let expected_level = Array::make(partition.length(), 0U)
    for cell_index, start in cell_starts[level] {
      let end = if cell_index + 1 < cell_starts[level].length() {
        cell_starts[level][cell_index + 1]
      } else {
        partition.length()
      }
      let cell_id = partition[start]
      for node in start..<end {
        expected_level[node] = cell_id
      }
    }
    expected.push(expected_level)
  }
  expected
}

///|
test "unit_tests/partitioner/bisection_to_partition.cpp::bisection_to_partition_tests/unsplitable_case" {
  let ids = [0U, 0U, 1U, 1U, 2U, 2U, 3U, 3U, 4U, 4U, 4U, 4U, 4U, 4U, 4U, 4U]
  let (partitions, num_cells) = bisection_to_partition(ids[:], [2, 4, 8, 16][:])
  assert_eq(partitions.length(), 4)
  assert_eq(num_cells, [5U, 3U, 2U, 1U])
  let expected = expected_partition_levels(partitions, [
    [0, 2, 4, 6, 8],
    [0, 4, 8],
    [0, 8],
    [0],
  ])
  assert_partition_levels(partitions, expected)
}

///|
test "unit_tests/partitioner/bisection_to_partition.cpp::bisection_to_partition_tests/power_of_two_case" {
  let ids_1 = [0U, 0U, 1U, 1U, 2U, 2U, 3U, 3U, 4U, 4U, 5U, 5U]
  let (partitions, num_cells) = bisection_to_partition(
    ids_1[:],
    [2, 4, 8, 16][:],
  )
  assert_eq(partitions.length(), 4)
  assert_eq(num_cells, [6U, 3U, 2U, 1U])
  let expected = expected_partition_levels(partitions, [
    [0, 2, 4, 6, 8, 10],
    [0, 4, 8],
    [0, 8],
    [0],
  ])
  assert_partition_levels(partitions, expected)

  let ids_2 = [0U, 0U, 2U, 2U, 4U, 4U, 6U, 6U, 16U, 16U, 18U, 18U]
  let (partitions_2, _) = bisection_to_partition(ids_2[:], [2, 4, 8, 16][:])
  assert_partition_levels(partitions_2, expected)

  let ids_3 = [40U, 40U, 41U, 41U, 42U, 42U, 43U, 43U, 44U, 44U, 45U, 45U]
  let (partitions_3, _) = bisection_to_partition(ids_3[:], [2, 4, 8, 16][:])
  assert_partition_levels(partitions_3, expected)
}

///|
test "unit_tests/partitioner/bisection_to_partition.cpp::bisection_to_partition_tests/non_factor_two_case" {
  let ids_1 = [0U, 0U, 1U, 1U, 2U, 2U, 3U, 3U, 4U, 4U, 5U, 5U]
  let (partitions, num_cells) = bisection_to_partition(
    ids_1[:],
    [2, 4, 6, 12][:],
  )
  assert_eq(partitions.length(), 4)
  assert_eq(num_cells, [6U, 3U, 3U, 1U])
  let expected = expected_partition_levels(partitions, [
    [0, 2, 4, 6, 8, 10],
    [0, 4, 8],
    [0, 4, 8],
    [0],
  ])
  assert_partition_levels(partitions, expected)

  let ids_2 = [0U, 0U, 2U, 2U, 4U, 4U, 6U, 6U, 16U, 16U, 18U, 18U]
  let (partitions_2, _) = bisection_to_partition(ids_2[:], [2, 4, 6, 12][:])
  assert_partition_levels(partitions_2, expected)

  let ids_3 = [40U, 40U, 41U, 41U, 42U, 42U, 43U, 43U, 44U, 44U, 45U, 45U]
  let (partitions_3, _) = bisection_to_partition(ids_3[:], [2, 4, 6, 12][:])
  assert_partition_levels(partitions_3, expected)
}
