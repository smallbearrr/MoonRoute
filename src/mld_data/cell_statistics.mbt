// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/cell_statistics.hpp

///|
pub(open) trait PartitionStatistics {
  fn number_of_levels(Self) -> Int32
  fn number_of_cells(Self, Int32) -> UInt32
}

///|
pub(open) trait CellStatistics {
  fn source_nodes(Self) -> Array[UInt32]
  fn destination_nodes(Self) -> Array[UInt32]
}

///|
pub(open) trait CellStorageStatistics {
  fn unfilled_cell(Self, Int32, UInt32) -> &CellStatistics
}

///|
pub fn[Partition : PartitionStatistics, Storage : CellStorageStatistics] print_cell_statistics(
  partition : Partition,
  storage : Storage,
) -> Unit {
  let mut log = @base.Log::new(@base.LogInfo)
  log = log.write("Cells statistics per level")
  log.flush()

  for level = 1; level < partition.number_of_levels(); level = level + 1 {
    let number_of_cells = partition.number_of_cells(level)
    let mut sources = 0UL
    let mut destinations = 0UL
    let mut boundary_nodes = 0UL
    let mut entries = 0UL
    for cell_id = 0U; cell_id < number_of_cells; cell_id = cell_id + 1U {
      let cell = storage.unfilled_cell(level, cell_id)
      let source_nodes = cell.source_nodes()
      let destination_nodes = cell.destination_nodes()
      sources += source_nodes.length().to_uint64()
      destinations += destination_nodes.length().to_uint64()

      let boundary : Array[UInt32] = Array::new()
      for node in source_nodes {
        if !boundary.contains(node) {
          boundary.push(node)
        }
      }
      for node in destination_nodes {
        if !boundary.contains(node) {
          boundary.push(node)
        }
      }
      boundary_nodes += boundary.length().to_uint64()
      entries += source_nodes.length().to_uint64() *
        destination_nodes.length().to_uint64()
    }

    sources /= number_of_cells.to_uint64()
    destinations /= number_of_cells.to_uint64()

    let bytes = 2UL * entries * 4UL
    let mut log = @base.Log::new(@base.LogInfo)
    log = log.write(
      "Level \{level} #cells \{number_of_cells} #boundary nodes \{boundary_nodes}, sources: avg. \{sources}, destinations: avg. \{destinations}, entries: \{entries} (\{bytes} bytes)",
    )
    log.flush()
  }
}
