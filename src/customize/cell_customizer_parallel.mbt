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
  let weight_duration = weight.value().reinterpret_as_uint().to_uint64() |
    (duration.value().reinterpret_as_uint().to_uint64() << 32)
  block.set_int64(slot, weight_duration.reinterpret_as_int64())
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
  let weight_duration = block.get_int64(slot).reinterpret_as_uint64()
  (
    @base.to_alias(weight_duration.to_uint().reinterpret_as_int()),
    @base.to_alias((weight_duration >> 32).to_uint().reinterpret_as_int()),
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
priv struct CellLevelWork {
  offsets : Array[Int32]
  entries : Int32
  assigned : Array[Array[Int32]]
  owner : Array[Int32]
}

///|
fn CellLevelWork::plan(
  partition : @mld_data.MultiLevelPartition,
  cells : @mld_data.CellStorage,
  level : @base.LevelID,
  workers : Int32,
  metric_size : Int32,
) -> CellLevelWork raise {
  let count = partition.get_number_of_cells(level).reinterpret_as_int()
  let offsets = Array::make(count, 0)
  let costs = Array::make(count, 0)
  let order : Array[Int32] = []
  let mut entries = 0
  for id in 0..<count {
    let cell = cells.get_unfilled_cell(level, id.reinterpret_as_uint())
    let size = cell.get_number_of_source_nodes().to_uint64() *
      cell.get_number_of_destination_nodes().to_uint64()
    guard size <= (metric_size - entries).to_uint64() else {
      raise @base.exception("cell matrices exceed metric capacity")
    }
    if size != 0UL {
      offsets[id] = entries
      costs[id] = size.to_int()
      order.push(id)
      entries += size.to_int()
    }
  }
  // Start with the cells with the most boundary pairs. Locally each worker
  // reuses the same search buffers across its assigned cells and filters.
  order.sort_by((left, right) => costs[right].compare(costs[left]))
  let assigned : Array[Array[Int32]] = Array::makei(workers, _ => [])
  let owner = Array::make(count, -1)
  let loads = Array::make(workers, 0)
  for id in order {
    let mut least_loaded = 0
    for worker in 1..<workers {
      if loads[worker] < loads[least_loaded] {
        least_loaded = worker
      }
    }
    loads[least_loaded] += costs[id]
    assigned[least_loaded].push(id)
    owner[id] = least_loaded
  }
  { offsets, entries, assigned, owner, }
}

///|
fn[Graph : CellGraph] CellCustomizer::customize_with_workers(
  self : CellCustomizer,
  graph : Graph,
  cells : @mld_data.CellStorage,
  filtered_metrics : ArrayView[FilteredCellMetric],
  workers : UInt32,
) -> Unit raise {
  self.clear_search_stats()
  if filtered_metrics.is_empty() {
    return
  }
  let workers = if workers == 0U {
    @sys.hardware_concurrency()
  } else {
    workers
  }
  let levels = self.partition.get_number_of_levels().to_int()
  let mut max_cells = 0U
  for level in 1..<levels {
    max_cells = max_cells.max(
      self.partition.get_number_of_cells(level.to_byte()),
    )
  }
  let workers = @sys.spmd_worker_count(
    workers.min(max_cells).reinterpret_as_int(),
  )
  if workers <= 1 {
    self.customize_all_sequential(graph, cells, filtered_metrics)
    return
  }
  let plans : Array[CellLevelWork] = []
  let mut max_entries = 0
  let metric_size = filtered_metrics[0].metric.weights().size()
  for level in 1..<levels {
    let plan = CellLevelWork::plan(
      self.partition,
      cells,
      level.to_byte(),
      workers,
      metric_size,
    )
    plans.push(plan)
    max_entries = max_entries.max(plan.entries)
  }
  if max_entries == 0 {
    return
  }
  let node_cells_by_level = Array::makei(plans.length(), index => {
    self.make_subcell_index(graph, (index + 1).to_byte())
  })
  // The parent materializes all rows. A child only needs the matrices of
  // subcells inside the cells that it will search at the next level.
  let child_inputs : Array[Array[Array[Int32]]] = []
  for level in 1..<levels {
    let inputs : Array[Array[Int32]] = Array::makei(workers, _ => [])
    let plan = plans[level - 1]
    for id, owner in plan.owner {
      if owner < 0 {
        continue
      }
      inputs[0].push(id)
      if level + 1 < levels {
        let cell = cells.get_unfilled_cell(
          level.to_byte(),
          id.reinterpret_as_uint(),
        )
        let source = cell.get_source_nodes()[0]
        let parent = self.partition.get_cell((level + 1).to_byte(), source)
        let next_worker = plans[level].owner[parent.reinterpret_as_int()]
        if next_worker > 0 {
          inputs[next_worker].push(id)
        }
      }
    }
    child_inputs.push(inputs)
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
  let node_count = graph.number_of_nodes()
  let okay = @sys.spmd_run(workers, (worker, barrier) => {
    let heap : CellHeap[Int32] = @ds.QueryHeap::new(node_count)
    let destination_stamps = DestinationStamps::new(node_count)
    for index, plan in plans {
      if plan.entries == 0 {
        continue
      }
      let level = (index + 1).to_byte()
      for id in plan.assigned[worker] {
        for filter, filtered in filtered_metrics {
          let cell_start = filter.to_int64() * plan.entries.to_int64() +
            plan.offsets[id].to_int64()
          self.customize_rows(
            graph,
            heap,
            destination_stamps,
            cells,
            filtered.allowed_nodes,
            filtered.metric,
            level,
            id.reinterpret_as_uint(),
            node_cells_by_level[index][:],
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
      guard barrier.wait() else { return }
      for filter, filtered in filtered_metrics {
        let filter_start = filter.to_int64() * plan.entries.to_int64()
        for id in child_inputs[index][worker] {
          let cell = cells.get_cell(
            filtered.metric,
            level,
            id.reinterpret_as_uint(),
          )
          let columns = cell.get_destination_nodes().length()
          let cell_start = filter_start + plan.offsets[id].to_int64()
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
      // A worker may reuse the shared rows only after all readers finish.
      guard barrier.wait() else { return }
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
  let node_cells_by_level = Array::makei(
    self.partition.get_number_of_levels().to_int() - 1,
    index => self.make_subcell_index(graph, (index + 1).to_byte()),
  )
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
        node_cells_by_level[level - 1][:],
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
  let node_cells = self.make_subcell_index(graph, level)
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
            node_cells[:],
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
