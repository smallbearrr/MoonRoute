// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/bisection_to_partition.hpp, src/partitioner/bisection_to_partition.cpp

///|
priv struct CellBisection {
  begin : Int32
  mut end : Int32
  mut bit : Int32
  mut tabu : Bool
}

///|
fn get_large_cells(
  max_cell_size : Int32,
  cells : Array[CellBisection],
) -> Array[Int32] {
  let large_cells : Array[Int32] = []
  for index, cell in cells {
    if !cell.tabu && cell.end - cell.begin > max_cell_size {
      large_cells.push(index)
    }
  }
  large_cells
}

///|
fn cells_to_partition(
  cells : Array[CellBisection],
  permutation : Array[Int32],
) -> Partition {
  let partition = Array::make(permutation.length(), @base.INVALID_CELL_ID)
  for cell_id, cell in cells {
    for index in cell.begin..<cell.end {
      partition[permutation[index]] = cell_id.reinterpret_as_uint()
    }
  }
  partition
}

///|
fn partition_level(
  node_to_bisection_id : ArrayView[@base.BisectionID],
  max_cell_size : Int32,
  permutation : Array[Int32],
  cells : Array[CellBisection],
) -> Unit {
  let mut large_cells = get_large_cells(max_cell_size, cells)
  while large_cells.length() > 0 {
    for cell_index in large_cells {
      let cell = cells[cell_index]
      let mut sum = 0U
      for index in cell.begin..<cell.end {
        sum = sum | node_to_bisection_id[permutation[index]]
      }
      let mask = ((1UL << (cell.bit + 1)) - 1UL).to_uint()
      let masked_sum = sum & mask
      if masked_sum == 0U {
        cell.tabu = true
        continue
      }
      let bit = @base.msb(masked_sum.to_uint64())
      let is_left_mask = 1U << bit
      let mut left = cell.begin
      let mut right = cell.end - 1
      while left <= right {
        while left <= right &&
              (node_to_bisection_id[permutation[left]] & is_left_mask) != 0U {
          left += 1
        }
        while left <= right &&
              (node_to_bisection_id[permutation[right]] & is_left_mask) == 0U {
          right -= 1
        }
        if left < right {
          let value = permutation[left]
          permutation[left] = permutation[right]
          permutation[right] = value
          left += 1
          right -= 1
        }
      }
      let middle = left
      if bit > 0 {
        cell.bit = bit - 1
      } else {
        cell.tabu = true
      }
      if middle != cell.begin && middle != cell.end {
        let old_end = cell.end
        cell.end = middle
        cells.push({
          begin: middle,
          end: old_end,
          bit: cell.bit,
          tabu: cell.tabu,
        })
      }
    }
    large_cells = get_large_cells(max_cell_size, cells)
  }
}

///|
pub fn bisection_to_partition(
  node_to_bisection_id : ArrayView[@base.BisectionID],
  max_cell_sizes : ArrayView[Int32],
) -> (Array[Partition], Array[UInt32]) {
  let permutation = Array::make(node_to_bisection_id.length(), 0)
  for index in 0..<permutation.length() {
    permutation[index] = index
  }
  let cells : Array[CellBisection] = [
    { begin: 0, end: node_to_bisection_id.length(), bit: 31, tabu: false, },
  ]
  let partitions : Array[Partition] = Array::make(max_cell_sizes.length(), [])
  let num_cells = Array::make(max_cell_sizes.length(), 0U)
  for reverse_index in 0..<max_cell_sizes.length() {
    let level_index = max_cell_sizes.length() - reverse_index - 1
    partition_level(
      node_to_bisection_id,
      max_cell_sizes[level_index],
      permutation,
      cells,
    )
    partitions[level_index] = cells_to_partition(cells, permutation)
    num_cells[level_index] = cells.length().reinterpret_as_uint()
  }
  (partitions, num_cells)
}
