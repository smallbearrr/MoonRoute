// MoonRoute infrastructure, no OSRM source.

///|
const INTERSECTIONS_PER_CHUNK : Int32 = 100

///|
const EXPANSION_CHUNKS_PER_BATCH : Int32 = 1024

///|
// Split dense ranges before running Lua. A single intersection stays intact.
const EXPANSION_CHUNK_TARGET_BYTES : Int64 = 1024L * 1024L

///|
const EXPANSION_BATCH_TARGET_BYTES : Int64 = 64L * 1024L * 1024L

///|
// ForkJoinBuffer addresses shared memory with signed 32-bit offsets.
const MAX_EXPANSION_BUFFER_BYTES : Int64 = 2147483647L

///|
// Payload size plus one (zero means missing), incoming edge count, CRC32,
// bytes included in that CRC32, and optional child CPU time.
const EXPANSION_HEADER_SIZE : Int32 = 28

///|
// Records begin with a kind: ordinary turn, delayed via-way turn, or warning.
const EXPANDED_TURN_SIZE : Int32 = 48

///|
const TURN_WARNING_SIZE : Int32 = 12

///|
fn export_turn(
  writer : @buffer.Buffer,
  data : EdgeWithTurnData,
  from : UInt32,
  to : UInt32,
  delayed : Bool,
) -> Unit {
  writer.write_int_le(if delayed { 1 } else { 0 })
  writer.write_uint_le(data.edge.source)
  writer.write_uint_le(data.edge.target)
  writer.write_int_le(data.edge.data.weight.value())
  writer.write_int_le(data.edge.data.duration.value())
  writer.write_uint_le(data.edge.data.distance.value().reinterpret_as_uint())
  writer.write_uint_le(data.index.from_id)
  writer.write_uint_le(data.index.to_id)
  writer.write_int16_le(data.weight.value())
  writer.write_int16_le(data.duration.value())
  writer.write_uint_le(from)
  writer.write_uint_le(to)
  // The turn index and the uncompressed turn share the intersection ID.
  writer.write_uint_le(data.index.via_id)
}

///|
fn export_turn_warning(
  writer : @buffer.Buffer,
  node : @base.NodeID,
  is_uturn : Bool,
) -> Unit {
  writer.write_int_le(2)
  writer.write_uint_le(node)
  writer.write_int_le(if is_uturn { 1 } else { 0 })
}

///|
fn expansion_node_byte_bound(
  graph : @model.NodeBasedDynamicGraph,
  restrictions : @restriction_graph.WayRestrictionMap,
  has_duplicates : Bool,
  intersection : UInt32,
) -> Int64 {
  let degree = graph.get_out_degree(intersection).to_int64()
  if degree == 0L {
    return 0L
  }
  // Each adjacent edge can supply one incoming and one outgoing edge.
  // Each pair can emit an ordinary turn, a warning and a turn per duplicate.
  let mut bytes_per_outgoing = degree *
    (EXPANDED_TURN_SIZE + TURN_WARNING_SIZE).to_int64()
  if has_duplicates {
    let first = graph.begin_edges(intersection)
    let end = graph.end_edges(intersection)
    for edge in first..<end {
      let from = graph.get_target(edge.reinterpret_as_uint())
      bytes_per_outgoing += restrictions
        .duplicated_node_ids(from, intersection)
        .length()
        .to_int64() *
        EXPANDED_TURN_SIZE.to_int64()
      if bytes_per_outgoing > MAX_EXPANSION_BUFFER_BYTES / degree {
        return MAX_EXPANSION_BUFFER_BYTES
      }
    }
  }
  if bytes_per_outgoing > MAX_EXPANSION_BUFFER_BYTES / degree {
    MAX_EXPANSION_BUFFER_BYTES
  } else {
    degree * bytes_per_outgoing
  }
}

///|
priv struct ExpansionChunk {
  first : Int32
  end : Int32
  slot_bytes : Int64
}

///|
fn plan_expansion_chunks(
  graph : @model.NodeBasedDynamicGraph,
  restrictions : @restriction_graph.WayRestrictionMap,
  node_count : Int32,
) -> Array[ExpansionChunk] {
  let chunks : Array[ExpansionChunk] = []
  let has_duplicates = restrictions.number_of_duplicated_nodes() > 0
  let header_bytes = EXPANSION_HEADER_SIZE.to_int64()
  let mut first = 0
  let mut payload_bytes = 0L
  for index in 0..<node_count {
    let node_bytes = expansion_node_byte_bound(
      graph,
      restrictions,
      has_duplicates,
      index.reinterpret_as_uint(),
    )
    if index > first &&
      (
        index - first == INTERSECTIONS_PER_CHUNK ||
        payload_bytes + node_bytes > EXPANSION_CHUNK_TARGET_BYTES
      ) {
      chunks.push({
        first,
        end: index,
        slot_bytes: header_bytes + payload_bytes,
      })
      first = index
      payload_bytes = 0L
    }
    payload_bytes += node_bytes
  }
  if first < node_count {
    chunks.push({
      first,
      end: node_count,
      slot_bytes: header_bytes + payload_bytes,
    })
  }
  chunks
}

///|
fn EdgeBasedGraphFactory::import_turns(
  self : Self,
  records : Bytes,
  emit : EmitExpandedTurn,
) -> Unit raise {
  for start = 0; start < records.length(); {
    let remaining = records.length() - start
    guard remaining >= 4 else {
      raise @base.exception("truncated edge expansion record")
    }
    let kind = records.unsafe_read_uint32_le(start)
    if kind == 2U {
      guard remaining >= TURN_WARNING_SIZE else {
        raise @base.exception("truncated turn warning")
      }
      self.log_uturn_warning(
        records.unsafe_read_uint32_le(start + 4),
        records.unsafe_read_uint32_le(start + 8) != 0U,
      )
      continue start + TURN_WARNING_SIZE
    }
    guard kind <= 1U && remaining >= EXPANDED_TURN_SIZE else {
      raise @base.exception("invalid expanded turn record")
    }
    let via = records.unsafe_read_uint32_le(start + 44)
    let edge = @model.EdgeBasedEdge::with_values(
      records.unsafe_read_uint32_le(start + 4),
      records.unsafe_read_uint32_le(start + 8),
      @base.SPECIAL_NODEID,
      @base.to_alias(
        records.unsafe_read_uint32_le(start + 12).reinterpret_as_int(),
      ),
      @base.to_alias(
        records.unsafe_read_uint32_le(start + 16).reinterpret_as_int(),
      ),
      @base.to_alias(
        Float::reinterpret_from_uint(records.unsafe_read_uint32_le(start + 20)),
      ),
      true,
      false,
    )
    emit(
      {
        edge,
        index: {
          from_id: records.unsafe_read_uint32_le(start + 24),
          via_id: via,
          to_id: records.unsafe_read_uint32_le(start + 28),
        },
        weight: @base.to_alias(
          Int16::reinterpret_from_uint16(
            records.unsafe_read_uint16_le(start + 32),
          ),
        ),
        duration: @base.to_alias(
          Int16::reinterpret_from_uint16(
            records.unsafe_read_uint16_le(start + 34),
          ),
        ),
      },
      records.unsafe_read_uint32_le(start + 36),
      records.unsafe_read_uint32_le(start + 40),
      kind == 1U,
    )
    continue start + EXPANDED_TURN_SIZE
  }
}

///|
fn EdgeBasedGraphFactory::expand_turn_ranges(
  self : Self,
  expansion : TurnExpansion,
  node_count : Int32,
  workers : UInt32,
  progress : @base.Percent,
  emit : EmitExpandedTurn,
) -> Int32 raise {
  let parent_pid = @sys.shm_process_id()
  let mut incoming_edges = 0
  let scratch = ExpansionScratch::new()
  let warn = (node, is_uturn) => self.log_uturn_warning(node, is_uturn)
  let immutable_turn_inputs = expansion.scripting_environment.turn_processing_is_pure()
  let stage_timing = @sys.fs_getenv("OSRM_EXTRACT_STAGE_TIMING") is Some("1")
  fn do_sequential(first : Int32, last : Int32) -> Unit raise {
    let checksum = @ds.ConnectivityChecksum::new()
    let result = self.expand_turn_range(
      expansion, first, last, scratch, checksum, immutable_turn_inputs, emit, warn,
    )
    incoming_edges += result.incoming_edges
    self.connectivity_checksum = checksum.update_checksum(
      self.connectivity_checksum,
    )
  }
  guard node_count > 1 &&
    workers > 1U &&
    parent_pid > 0 &&
    immutable_turn_inputs else {
    let checksum = @ds.ConnectivityChecksum::new()
    for first = 0; first < node_count; {
      let end = first + (node_count - first).min(INTERSECTIONS_PER_CHUNK)
      if immutable_turn_inputs {
        let result = self.expand_turn_range(
          expansion, first, end, scratch, checksum, true, emit, warn,
        )
        incoming_edges += result.incoming_edges
      } else {
        do_sequential(first, end)
      }
      progress.print_addition((end - first).reinterpret_as_uint())
      continue end
    }
    if immutable_turn_inputs {
      self.connectivity_checksum = checksum.update_checksum(
        self.connectivity_checksum,
      )
    }
    return incoming_edges
  }

  let chunks = plan_expansion_chunks(
    self.node_based_graph,
    expansion.way_restriction_map,
    node_count,
  )
  let mut replayed = 0
  for first = 0; first < chunks.length(); {
    let mut count = 1
    let mut slot_bytes = chunks[first].slot_bytes
    while count < EXPANSION_CHUNKS_PER_BATCH && count < chunks.length() - first {
      let wider_slot = slot_bytes.max(chunks[first + count].slot_bytes)
      if wider_slot * (count + 1).to_int64() > EXPANSION_BATCH_TARGET_BYTES {
        break
      }
      slot_bytes = wider_slot
      count += 1
    }
    // The fork-join primitive runs a single slot in the parent. Pad a
    // singleton batch so a dense intersection still runs in a child.
    let slots = count.max(2)
    let shared = if slot_bytes * slots.to_int64() <= MAX_EXPANSION_BUFFER_BYTES {
      Some(@sys.ForkJoinBuffer::new(slots, slot_bytes.to_int())) catch {
        _ => None
      }
    } else {
      None
    }
    if shared is Some(output) {
      defer output.close()
      let worker_count = workers
        .min(slots.reinterpret_as_uint())
        .reinterpret_as_int()
      let batch_start = if stage_timing {
        Some(@bench.monotonic_clock_start())
      } else {
        None
      }
      self.write_expansion_batch(
        expansion,
        chunks[first:first + count],
        output,
        slots,
        worker_count,
        parent_pid,
      )
      let mut child_cpu_sum = 0.0
      let mut child_cpu_max = 0.0
      for slot in 0..<count {
        let child_cpu = output.get_double(slot, offset=20)
        child_cpu_sum += child_cpu
        child_cpu_max = child_cpu_max.max(child_cpu)
      }
      let replay_start = if stage_timing {
        Some(@bench.monotonic_clock_start())
      } else {
        None
      }
      for slot in 0..<count {
        let chunk = chunks[first + slot]
        let size = output.get_int(slot) - 1
        if size < 0 {
          do_sequential(chunk.first, chunk.end)
        } else {
          let data = output.get_bytes(slot, EXPANSION_HEADER_SIZE, size)
          self.import_turns(data, emit)
          incoming_edges += output.get_int(slot, offset=4)
          self.connectivity_checksum = @inflate.crc32_combine(
            self.connectivity_checksum,
            output.get_int(slot, offset=8).reinterpret_as_uint(),
            output.get_int64(slot, offset=12),
          )
          replayed += 1
        }
        progress.print_addition((chunk.end - chunk.first).reinterpret_as_uint())
      }
      if batch_start is Some(start) {
        let batch_elapsed = @bench.monotonic_clock_end(start)
        let replay_elapsed = match replay_start {
          Some(replay) => @bench.monotonic_clock_end(replay)
          None => 0.0
        }
        let log_timing = (name : String, elapsed : Double) => {
          @base.Log::new(@base.LogInfo)
          .write("Stage timing: \{name} \{elapsed / 1000.0}ms")
          .flush()
        }
        log_timing("Edge expansion batch and wait", batch_elapsed)
        log_timing("Edge expansion child CPU sum", child_cpu_sum)
        let chunk_node_count = chunks[first + count - 1].end -
          chunks[first].first
        if chunk_node_count > 0 {
          log_timing(
            "Edge expansion child CPU per node",
            child_cpu_sum / chunk_node_count.to_double(),
          )
        }
        log_timing(
          "Edge expansion estimated idle and scheduling",
          (batch_elapsed - child_cpu_max).max(0.0),
        )
        log_timing("Edge expansion ordered replay", replay_elapsed)
      }
    } else {
      for chunk in chunks[first:first + count] {
        do_sequential(chunk.first, chunk.end)
        progress.print_addition((chunk.end - chunk.first).reinterpret_as_uint())
      }
    }
    continue first + count
  }
  if replayed > 0 {
    @base.Log::new(LogDebug)
    .write(
      "Merged \{replayed} of \{chunks.length()} edge expansion chunks from child processes",
    )
    .flush()
  }
  incoming_edges
}

///|
fn EdgeBasedGraphFactory::write_expansion_batch(
  self : Self,
  expansion : TurnExpansion,
  chunks : ArrayView[ExpansionChunk],
  output : @sys.ForkJoinBuffer,
  slots : Int32,
  workers : Int32,
  parent_pid : Int32,
) -> Unit raise {
  @sys.fork_join_start(slots, output, workers~, clear=false, (
    start,
    end,
    shared,
  ) => {
    if @sys.shm_process_id() == parent_pid {
      // The caller replays missing chunks with the original error semantics.
      return
    }
    let writer = @buffer.Buffer()
    let scratch = ExpansionScratch::new()
    let emit : EmitExpandedTurn = (data, from, to, delayed) => {
      export_turn(writer, data, from, to, delayed)
    }
    let warn = (node, is_uturn) => export_turn_warning(writer, node, is_uturn)
    for slot in start..<end.min(chunks.length()) {
      let chunk = chunks[slot]
      writer.reset()
      let timer = if @sys.fs_getenv("OSRM_EXTRACT_STAGE_TIMING") is Some("1") {
        Some(@bench.monotonic_clock_start())
      } else {
        None
      }
      let checksum = @ds.ConnectivityChecksum::new()
      let result = self.expand_turn_range(
        expansion,
        chunk.first,
        chunk.end,
        scratch,
        checksum,
        true,
        emit,
        warn,
      ) catch {
        _ => continue
      }
      shared.set_bytes(slot, EXPANSION_HEADER_SIZE, writer.to_bytes())
      shared.set_int(slot, result.incoming_edges, offset=4)
      shared.set_int(
        slot,
        checksum.update_checksum(0U).reinterpret_as_int(),
        offset=8,
      )
      shared.set_int64(slot, result.byte_count, offset=12)
      if timer is Some(start) {
        shared.set_double(slot, @bench.monotonic_clock_end(start), offset=20)
      }
      shared.set_int(slot, writer.length() + 1)
    }
  }).wait()
}
