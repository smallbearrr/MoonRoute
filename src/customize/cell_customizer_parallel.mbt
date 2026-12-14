// MoonRoute infrastructure, no OSRM source.

///|
const CELL_RESULT_BYTES : Int32 = 12

///|
priv struct CellResultBuffers {
  blocks : Array[@sys.ForkJoinBuffer]
  entries_per_block : Int32
}

///|
fn CellResultBuffers::write(
  self : CellResultBuffers,
  index : Int32,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
) -> Unit raise {
  let block = self.blocks[index / self.entries_per_block]
  let slot = index % self.entries_per_block
  block.set_int(slot, weight.value())
  block.set_int(slot, duration.value(), offset=4)
  block.set_int(
    slot,
    distance.value().reinterpret_as_uint().reinterpret_as_int(),
    offset=8,
  )
}

///|
fn CellResultBuffers::read(
  self : CellResultBuffers,
  index : Int32,
) -> (@base.EdgeWeight, @base.EdgeDuration, @base.EdgeDistance) raise {
  let block = self.blocks[index / self.entries_per_block]
  let slot = index % self.entries_per_block
  (
    @base.to_alias(block.get_int(slot)),
    @base.to_alias(block.get_int(slot, offset=4)),
    @base.to_alias(
      Float::reinterpret_from_uint(
        block.get_int(slot, offset=8).reinterpret_as_uint(),
      ),
    ),
  )
}

///|
fn[Graph : CellGraph] CellCustomizer::customize_with_workers(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  workers : UInt32,
) -> Unit raise {
  let workers = if workers == 0U {
    @sys.hardware_concurrency()
  } else {
    workers
  }
  if workers <= 1U {
    self.customize_all_cells(graph, cells, allowed_nodes, metric)
    return
  }
  // Each child inherits its own search state and reuses it for its cells.
  let heap : CellHeap[Int32] = @ds.QueryHeap::new(graph.number_of_nodes())
  let destination_stamps = DestinationStamps::new(allowed_nodes.length())
  for level in 1..<self.partition.get_number_of_levels().to_int() {
    let level_id = level.to_byte()
    let count = self.partition
      .get_number_of_cells(level_id)
      .reinterpret_as_int()
    if count <= 1 ||
      !self.try_customize_level_in_parallel(
        graph, heap, destination_stamps, cells, allowed_nodes, metric, level_id,
        count, workers,
      ) {
      self.customize_level(
        graph, heap, destination_stamps, cells, allowed_nodes, metric, level_id,
        count,
      )
    }
  }
}

///|
fn[Graph : CellGraph] CellCustomizer::try_customize_level_in_parallel(
  self : CellCustomizer,
  graph : Graph,
  heap : CellHeap[Int32],
  destination_stamps : DestinationStamps,
  cells : @mld_data.CellStorage,
  allowed_nodes : ArrayView[Bool],
  metric : @mld_data.CellMetric,
  level : @base.LevelID,
  count : Int32,
  workers : UInt32,
  entries_per_block~ : Int32 = 2147483647 / CELL_RESULT_BYTES,
) -> Bool raise {
  // Cells can have different matrix sizes. Pack each matrix at its prefix sum.
  let offsets = FixedArray::make(count, 0)
  let metric_size = metric.weights().size()
  let mut size = 0
  for id in 0..<count {
    let cell = cells.get_unfilled_cell(level, id.reinterpret_as_uint())
    let entries = cell.get_number_of_source_nodes().to_uint64() *
      cell.get_number_of_destination_nodes().to_uint64()
    guard entries <= (metric_size - size).to_uint64() else {
      raise @base.exception("cell matrices exceed metric capacity")
    }
    offsets[id] = size
    size += entries.to_int()
  }
  if size == 0 {
    return false
  }
  // Use a single join for the layer. Its work range indexes cells, while
  // results index matrix entries across blocks with 32-bit byte offsets.
  let work = @sys.ForkJoinBuffer::new(count, 1) catch { _ => return false }
  defer work.close()
  let blocks : Array[@sys.ForkJoinBuffer] = []
  defer (for block in blocks {
    block.close()
  })
  for start = 0; start < size; {
    let length = entries_per_block.min(size - start)
    let block = @sys.ForkJoinBuffer::new(length, CELL_RESULT_BYTES) catch {
      _ => return false
    }
    blocks.push(block)
    continue start + length
  }
  let results : CellResultBuffers = { blocks, entries_per_block, }
  // A sequential retry overwrites every entry the parent will copy, including
  // any entries a failed child already wrote.
  @sys.fork_join(
    count,
    work,
    workers=workers.min(count.reinterpret_as_uint()).reinterpret_as_int(),
    (start, end, _) => {
      for id in start..<end {
        self.customize_rows(
          graph,
          heap,
          destination_stamps,
          cells,
          allowed_nodes,
          metric,
          level,
          id.reinterpret_as_uint(),
          (cell, _, row) => {
            let destinations = cell.get_destination_nodes()
            let row_start = offsets[id] + row * destinations.length()
            for column, destination in destinations {
              let (weight, duration, distance) = cell_values(heap, destination)
              results.write(row_start + column, weight, duration, distance)
            }
          },
        )
      }
    },
  )
  // Only the parent commits these rows, before any higher level reads them.
  for id in 0..<count {
    let cell = cells.get_cell(metric, level, id.reinterpret_as_uint())
    let columns = cell.get_number_of_destination_nodes().reinterpret_as_int()
    for row, source in cell.get_source_nodes() {
      if !allowed_nodes[source.reinterpret_as_int()] {
        continue
      }
      let weights = cell.get_out_weight(source)
      let durations = cell.get_out_duration(source)
      let distances = cell.get_out_distance(source)
      let row_start = offsets[id] + row * columns
      for column in 0..<columns {
        let (weight, duration, distance) = results.read(row_start + column)
        weights[column] = weight
        durations[column] = duration
        distances[column] = distance
      }
    }
  }
  true
}
