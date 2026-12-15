// MoonRoute infrastructure, no OSRM source.

///|
const CELL_RESULT_BYTES : Int32 = 12

///|
priv struct CellResultBuffers {
  blocks : Array[@sys.ForkJoinBuffer]
  entries_per_block : Int64
}

///|
fn CellResultBuffers::write(
  self : CellResultBuffers,
  index : Int64,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
  distance : @base.EdgeDistance,
) -> Unit raise {
  let block = self.blocks[(index / self.entries_per_block).to_int()]
  let slot = (index % self.entries_per_block).to_int()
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
  index : Int64,
) -> (@base.EdgeWeight, @base.EdgeDuration, @base.EdgeDistance) raise {
  let block = self.blocks[(index / self.entries_per_block).to_int()]
  let slot = (index % self.entries_per_block).to_int()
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
priv struct FilteredCellMetric {
  allowed_nodes : ArrayView[Bool]
  metric : @mld_data.CellMetric
}

///|
fn[Graph : CellGraph] CellCustomizer::customize_with_workers(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  filtered_metrics : ArrayView[FilteredCellMetric],
  workers : UInt32,
) -> Unit raise {
  if filtered_metrics.is_empty() {
    return
  }
  let workers = if workers == 0U {
    @sys.hardware_concurrency()
  } else {
    workers
  }
  let node_count = graph.number_of_nodes()
  let mut max_cells = 0
  let mut max_entries = 0
  for level in 1..<self.partition.get_number_of_levels().to_int() {
    let level_id = level.to_byte()
    let count = self.partition
      .get_number_of_cells(level_id)
      .reinterpret_as_int()
    max_cells = max_cells.max(count)
    let mut entries = 0
    for id in 0..<count {
      let cell = cells.get_unfilled_cell(level_id, id.reinterpret_as_uint())
      entries += (cell.get_number_of_source_nodes().to_uint64() *
      cell.get_number_of_destination_nodes().to_uint64()).to_int()
    }
    max_entries = max_entries.max(entries)
  }
  let worker_count = @sys.spmd_worker_count(
    workers.min(max_cells.reinterpret_as_uint()).reinterpret_as_int(),
  )
  if worker_count <= 1 || max_entries == 0 {
    for filtered in filtered_metrics {
      self.customize_all_cells(
        graph,
        cells,
        filtered.allowed_nodes,
        filtered.metric,
      )
    }
    return
  }
  let blocks : Array[@sys.ForkJoinBuffer] = []
  defer (for block in blocks {
    block.close()
  })
  let entries_per_block = (2147483647 / CELL_RESULT_BYTES).to_int64()
  let result_size = max_entries.to_int64() *
    filtered_metrics.length().to_int64()
  for start = 0L; start < result_size; {
    let length = entries_per_block.min(result_size - start).to_int()
    let block = @sys.ForkJoinBuffer::new(length, CELL_RESULT_BYTES) catch {
      _ => {
        self.customize_all_sequential(graph, cells, filtered_metrics)
        return
      }
    }
    blocks.push(block)
    continue start + length.to_int64()
  }
  let results : CellResultBuffers = { blocks, entries_per_block, }
  let okay = @sys.spmd_run(worker_count, (worker, barrier) => {
    let heap : CellHeap[Int32] = @ds.QueryHeap::new(node_count)
    let destination_stamps = DestinationStamps::new(node_count)
    for level in 1..<self.partition.get_number_of_levels().to_int() {
      let level_id = level.to_byte()
      let count = self.partition
        .get_number_of_cells(level_id)
        .reinterpret_as_int()
      let offsets = FixedArray::make(count, 0)
      let mut entries_per_filter = 0
      for id in 0..<count {
        let cell = cells.get_unfilled_cell(level_id, id.reinterpret_as_uint())
        offsets[id] = entries_per_filter
        entries_per_filter += (cell.get_number_of_source_nodes().to_uint64() *
        cell.get_number_of_destination_nodes().to_uint64()).to_int()
      }
      let first = count * worker / worker_count
      let last = count * (worker + 1) / worker_count
      for id in first..<last {
        for filter, filtered in filtered_metrics {
          let cell_start = filter.to_int64() * max_entries.to_int64() +
            offsets[id].to_int64()
          self.customize_rows(
            graph,
            heap,
            destination_stamps,
            cells,
            filtered.allowed_nodes,
            filtered.metric,
            level_id,
            id.reinterpret_as_uint(),
            (cell, _, row) => {
              let columns = cell.get_destination_nodes().length()
              let row_start = cell_start + (row * columns).to_int64()
              for column, destination in cell.get_destination_nodes() {
                let (weight, duration, distance) = cell_values(
                  heap, destination,
                )
                results.write(
                  row_start + column.to_int64(),
                  weight,
                  duration,
                  distance,
                )
              }
            },
          )
        }
      }
      guard barrier.wait() else {
        raise @base.exception(
          "cell customization worker stopped before synchronization",
        )
      }
      // Each process owns a copy-on-write metric view. Apply the shared rows
      // in every process so higher-level searches observe completed lower levels.
      for filter, filtered in filtered_metrics {
        let filter_start = filter.to_int64() * max_entries.to_int64()
        for id in 0..<count {
          let cell = cells.get_cell(
            filtered.metric,
            level_id,
            id.reinterpret_as_uint(),
          )
          let columns = cell
            .get_number_of_destination_nodes()
            .reinterpret_as_int()
          let cell_start = filter_start + offsets[id].to_int64()
          for row, source in cell.get_source_nodes() {
            if !filtered.allowed_nodes[source.reinterpret_as_int()] {
              continue
            }
            let weights = cell.get_out_weight(source)
            let durations = cell.get_out_duration(source)
            let distances = cell.get_out_distance(source)
            let row_start = cell_start + (row * columns).to_int64()
            for column in 0..<columns {
              let (weight, duration, distance) = results.read(
                row_start + column.to_int64(),
              )
              weights[column] = weight
              durations[column] = duration
              distances[column] = distance
            }
          }
        }
      }
      guard barrier.wait() else {
        raise @base.exception(
          "cell customization worker stopped after synchronization",
        )
      }
    }
  })
  if !okay {
    self.customize_all_sequential(graph, cells, filtered_metrics)
  }
}

///|
fn[Graph : CellGraph] CellCustomizer::customize_all_sequential(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  filtered_metrics : ArrayView[FilteredCellMetric],
) -> Unit {
  let heap : CellHeap[Int32] = @ds.QueryHeap::new(graph.number_of_nodes())
  let stamps = DestinationStamps::new(graph.number_of_nodes())
  for filtered in filtered_metrics {
    for level in 1..<self.partition.get_number_of_levels().to_int() {
      let level_id = level.to_byte()
      let count = self.partition
        .get_number_of_cells(level_id)
        .reinterpret_as_int()
      self.customize_level(
        graph,
        heap,
        stamps,
        cells,
        filtered.allowed_nodes,
        filtered.metric,
        level_id,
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
  filtered_metrics : ArrayView[FilteredCellMetric],
  level : @base.LevelID,
  count : Int32,
  workers : UInt32,
  entries_per_block~ : Int32 = 2147483647 / CELL_RESULT_BYTES,
) -> Bool raise {
  // Every metric has the same cell layout. Compute the matrix offsets once.
  let offsets = FixedArray::make(count, 0)
  let metric_size = filtered_metrics[0].metric.weights().size()
  let mut entries_per_filter = 0
  for id in 0..<count {
    let cell = cells.get_unfilled_cell(level, id.reinterpret_as_uint())
    let entries = cell.get_number_of_source_nodes().to_uint64() *
      cell.get_number_of_destination_nodes().to_uint64()
    guard entries <= (metric_size - entries_per_filter).to_uint64() else {
      raise @base.exception("cell matrices exceed metric capacity")
    }
    offsets[id] = entries_per_filter
    entries_per_filter += entries.to_int()
  }
  if entries_per_filter == 0 {
    return false
  }
  // Workers own disjoint cells in every filter. Each filter has its own span
  // of results, split into blocks to keep byte offsets within 32 bits.
  let filter_stride = entries_per_filter.to_int64()
  let size = filter_stride * filtered_metrics.length().to_int64()
  let work = @sys.ForkJoinBuffer::new(count, 1) catch { _ => return false }
  defer work.close()
  let blocks : Array[@sys.ForkJoinBuffer] = []
  defer (for block in blocks {
    block.close()
  })
  for start = 0L; start < size; {
    let length = entries_per_block.to_int64().min(size - start).to_int()
    let block = @sys.ForkJoinBuffer::new(length, CELL_RESULT_BYTES) catch {
      _ => return false
    }
    blocks.push(block)
    continue start + length.to_int64()
  }
  let results : CellResultBuffers = {
    blocks,
    entries_per_block: entries_per_block.to_int64(),
  }
  // A sequential retry overwrites every entry the parent will copy, including
  // any entries a failed child already wrote.
  @sys.fork_join(
    count,
    work,
    workers=workers.min(count.reinterpret_as_uint()).reinterpret_as_int(),
    (start, end, _) => {
      for id in start..<end {
        for filter, filtered in filtered_metrics {
          let cell_start = filter.to_int64() * filter_stride +
            offsets[id].to_int64()
          self.customize_rows(
            graph,
            heap,
            destination_stamps,
            cells,
            filtered.allowed_nodes,
            filtered.metric,
            level,
            id.reinterpret_as_uint(),
            (cell, _, row) => {
              let destinations = cell.get_destination_nodes()
              let row_start = cell_start +
                (row * destinations.length()).to_int64()
              for column, destination in destinations {
                let (weight, duration, distance) = cell_values(
                  heap, destination,
                )
                results.write(
                  row_start + column.to_int64(),
                  weight,
                  duration,
                  distance,
                )
              }
            },
          )
        }
      }
    },
  )
  // Only the parent commits these rows, before any higher level reads them.
  for filter, filtered in filtered_metrics {
    let filter_start = filter.to_int64() * filter_stride
    for id in 0..<count {
      let cell = cells.get_cell(
        filtered.metric,
        level,
        id.reinterpret_as_uint(),
      )
      let columns = cell.get_number_of_destination_nodes().reinterpret_as_int()
      let cell_start = filter_start + offsets[id].to_int64()
      for row, source in cell.get_source_nodes() {
        if !filtered.allowed_nodes[source.reinterpret_as_int()] {
          continue
        }
        let weights = cell.get_out_weight(source)
        let durations = cell.get_out_duration(source)
        let distances = cell.get_out_distance(source)
        let row_start = cell_start + (row * columns).to_int64()
        for column in 0..<columns {
          let (weight, duration, distance) = results.read(
            row_start + column.to_int64(),
          )
          weights[column] = weight
          durations[column] = duration
          distances[column] = distance
        }
      }
    }
  }
  true
}
