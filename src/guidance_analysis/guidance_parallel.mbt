// MoonRoute infrastructure, no OSRM source.

///|
const GUIDANCE_BATCH_BYTES : Int32 = 64 * 1024 * 1024

///|
const GUIDANCE_CHUNK_BYTES : Int32 = 1024 * 1024

///|
const GUIDANCE_HEADER_SIZE : Int32 = 16

///|
fn write_guidance_event(writer : @buffer.Buffer, event : GuidanceEvent) -> Unit {
  match event {
    Intersection(index, incoming, outgoing) => {
      writer.write_byte(0)
      writer.write_int_le(index)
      writer.write_byte(incoming)
      writer.write_byte(outgoing)
    }
    Incoming => writer.write_byte(1)
    LaneDescription(masks) => {
      writer.write_byte(2)
      writer.write_int_le(masks.length())
      for mask in masks {
        writer.write_uint16_le(mask)
      }
    }
    LaneTuple(tuple) => {
      writer.write_byte(3)
      writer.write_byte(tuple.first.lanes_in_turn)
      writer.write_byte(tuple.first.first_lane_from_the_right)
      writer.write_uint16_le(tuple.second)
    }
    Classes(entry, bearing) => {
      writer.write_byte(4)
      writer.write_uint64_le(entry.hash())
      let bearings = bearing.getAvailableBearings()
      writer.write_int_le(bearings.length())
      for value in bearings {
        writer.write_uint16_le(value)
      }
    }
    Allowed(false) => writer.write_byte(5)
    Allowed(true) => writer.write_byte(6)
    Turn(data, delayed_count) => {
      writer.write_byte(7)
      writer.write_byte(data.turn_instruction.type_)
      writer.write_byte(data.turn_instruction.direction_modifier)
      writer.write_uint16_le(data.lane_data_id)
      writer.write_byte(
        (data.pre_turn_bearing.get() / @model.bearing_scale_value)
        .to_int()
        .to_byte(),
      )
      writer.write_byte(
        (data.post_turn_bearing.get() / @model.bearing_scale_value)
        .to_int()
        .to_byte(),
      )
      writer.write_int_le(delayed_count)
    }
  }
}

///|
fn replay_guidance_events(
  bytes : Bytes,
  end : Int32,
  emit : (GuidanceEvent) -> Unit,
) -> Unit raise @base.Exception {
  for offset = 0; offset < end; {
    let start = offset + 1
    match bytes[offset] {
      0 => {
        emit(
          Intersection(
            bytes.unsafe_read_uint32_le(start).reinterpret_as_int(),
            bytes[start + 4],
            bytes[start + 5],
          ),
        )
        continue start + 6
      }
      1 => {
        emit(Incoming)
        continue start
      }
      2 => {
        let count = bytes.unsafe_read_uint32_le(start).reinterpret_as_int()
        emit(
          LaneDescription(
            Array::makei(count, i => {
              bytes.unsafe_read_uint16_le(start + 4 + i * 2)
            }),
          ),
        )
        continue start + 4 + count * 2
      }
      3 => {
        emit(
          LaneTuple({
            first: @model.LaneTuple::with_values(bytes[start], bytes[start + 1]),
            second: bytes.unsafe_read_uint16_le(start + 2),
          }),
        )
        continue start + 4
      }
      4 => {
        let entry : @model.EntryClass = @io.Bytewise::from_bytes(
          bytes[start:start + 8],
        ) catch {
          _ => raise @base.exception("invalid guidance entry class")
        }
        let count = bytes.unsafe_read_uint32_le(start + 8).reinterpret_as_int()
        let bearing = @model.BearingClass::new()
        for i in 0..<count {
          bearing.add(bytes.unsafe_read_uint16_le(start + 12 + i * 2))
        }
        emit(Classes(entry, bearing))
        continue start + 12 + count * 2
      }
      5 | 6 => {
        emit(Allowed(bytes[offset] == 6))
        continue start
      }
      7 => {
        emit(
          Turn(
            {
              turn_instruction: @model.TurnInstruction::new(
                bytes[start],
                bytes[start + 1],
              ),
              lane_data_id: bytes.unsafe_read_uint16_le(start + 2),
              entry_class_id: 0,
              pre_turn_bearing: @model.TurnBearing::TurnBearing(
                value=bytes[start + 4].to_int().to_double() *
                  @model.bearing_scale_value,
              ),
              post_turn_bearing: @model.TurnBearing::TurnBearing(
                value=bytes[start + 5].to_int().to_double() *
                  @model.bearing_scale_value,
              ),
            },
            bytes.unsafe_read_uint32_le(start + 6).reinterpret_as_int(),
          ),
        )
        continue start + 10
      }
      _ => raise @base.exception("invalid guidance result")
    }
  }
}

///|
fn write_guidance_histogram(
  writer : @buffer.Buffer,
  counts : Map[Byte, UInt64],
) -> Unit {
  writer.write_int_le(counts.length())
  for key, count in counts {
    writer.write_byte(key)
    writer.write_uint64_le(count)
  }
}

///|
fn merge_guidance_histogram(
  bytes : Bytes,
  start : Int32,
  counts : Map[Byte, UInt64],
) -> Int32 {
  let count = bytes.unsafe_read_uint32_le(start).reinterpret_as_int()
  let first = start + 4
  for i in 0..<count {
    let offset = first + i * 9
    let key = bytes[offset]
    counts[key] = counts.get(key).unwrap_or(0UL) +
      bytes.unsafe_read_uint64_le(offset + 1)
  }
  first + count * 9
}

///|
fn write_guidance_chunk(
  scan : GuidanceScan,
  first : Int32,
  end : Int32,
  output : @sys.ForkJoinBuffer,
  slot : Int32,
  capacity : Int32,
) -> Unit raise {
  let stage_timing = @sys.fs_getenv("OSRM_EXTRACT_STAGE_TIMING") is Some("1")
  let timer = if stage_timing {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let writer = @buffer.Buffer()
  let next_lane = Ref(0)
  let statistics = StatisticsHandler::new(scan.lanes.turn_analysis.context)
  let lanes : TurnLaneHandler = {
    ..scan.lanes,
    turn_analysis: {
      ..scan.lanes.turn_analysis,
      statistics_handler: statistics,
    },
    count_called: 0UL,
    count_handled: 0UL,
    intern_description: masks => {
      write_guidance_event(writer, LaneDescription(masks))
      // The lane matcher only carries this value into the tuple.
      @base.INVALID_LANE_DESCRIPTIONID
    },
    intern_lane: tuple => {
      write_guidance_event(writer, LaneTuple(tuple))
      // Reference the tuple event within the current incoming edge.
      let index = next_lane.val
      next_lane.val += 1
      index.to_uint16()
    },
  }
  { ..scan, lanes, }.run(first, end, event => {
    if event is Incoming {
      next_lane.val = 0
    }
    write_guidance_event(writer, event)
  })
  let event_bytes = writer.length()
  writer.write_uint64_le(lanes.count_called)
  writer.write_uint64_le(lanes.count_handled)
  write_guidance_histogram(writer, statistics.type_counts)
  write_guidance_histogram(writer, statistics.modifier_counts)
  if writer.length() <= capacity {
    output.set_bytes(slot, GUIDANCE_HEADER_SIZE, writer.to_bytes())
    output.set_int(slot, event_bytes, offset=4)
    if timer is Some(start) {
      output.set_double(slot, @bench.monotonic_clock_end(start), offset=8)
    }
    output.set_int(slot, writer.length())
  }
}

///|
fn read_guidance_chunk(
  scan : GuidanceScan,
  results : GuidanceResults,
  first : Int32,
  end : Int32,
  output : @sys.ForkJoinBuffer,
  slot : Int32,
) -> Unit raise {
  let size = output.get_int(slot)
  if size == 0 {
    results.append_chunk(end - first, emit => scan.run(first, end, emit))
    return
  }
  let bytes = output.get_bytes(slot, GUIDANCE_HEADER_SIZE, size)
  let event_bytes = output.get_int(slot, offset=4)
  results.append_chunk(end - first, emit => {
    replay_guidance_events(bytes, event_bytes, emit)
  })
  let lanes = scan.lanes
  lanes.count_called += bytes.unsafe_read_uint64_le(event_bytes)
  lanes.count_handled += bytes.unsafe_read_uint64_le(event_bytes + 8)
  let statistics = lanes.turn_analysis.statistics_handler
  let offset = merge_guidance_histogram(
    bytes,
    event_bytes + 16,
    statistics.type_counts,
  )
  ignore(merge_guidance_histogram(bytes, offset, statistics.modifier_counts))
}

///|
fn annotate_guidance_parallel(
  scan : GuidanceScan,
  results : GuidanceResults,
  node_count : Int32,
  workers : Int32,
) -> Unit raise @base.Exception {
  let step = GUIDANCE_CHECKSUM_CHUNK_SIZE
  let chunk_count = (node_count - 1) / step + 1
  // Estimate storage from the number of adjacent edge pairs. A chunk with
  // larger lane descriptions can be replayed directly in the parent.
  let capacities = FixedArray::makei(chunk_count, chunk => {
    let first = chunk * step
    let end = first + (node_count - first).min(step)
    let mut bytes = 4096L
    for index in first..<end {
      let degree = scan.lanes.node_based_graph.get_out_degree(
        index.reinterpret_as_uint(),
      )
      if degree > 64 {
        return 0
      }
      let degree = degree.to_int64()
      bytes += 7L + degree * 24L + degree * degree * 20L
    }
    bytes.min(GUIDANCE_CHUNK_BYTES.to_int64()).to_int()
  })
  try {
    for start = 0; start < chunk_count; {
      let mut count = 1
      let mut capacity = capacities[start]
      while start + count < chunk_count {
        let largest = capacity.max(capacities[start + count])
        if largest + GUIDANCE_HEADER_SIZE > GUIDANCE_BATCH_BYTES / (count + 1) {
          break
        }
        capacity = largest
        count += 1
      }
      let output = @sys.ForkJoinBuffer::new(
        count,
        capacity + GUIDANCE_HEADER_SIZE,
      )
      defer (output.close() catch { _ => () })
      let batch_start = if @sys.fs_getenv("OSRM_EXTRACT_STAGE_TIMING")
        is Some("1") {
        Some(@bench.monotonic_clock_start())
      } else {
        None
      }
      @sys.fork_join(count, output, workers=workers.min(count), (
        begin,
        end,
        shared,
      ) => {
        for slot in begin..<end {
          let chunk = start + slot
          if capacities[chunk] > 0 {
            let first = chunk * step
            let last = first + (node_count - first).min(step)
            write_guidance_chunk(scan, first, last, shared, slot, capacity)
          }
        }
      })
      let batch_elapsed = match batch_start {
        Some(start) => @bench.monotonic_clock_end(start)
        None => 0.0
      }
      let mut child_cpu_sum = 0.0
      let mut child_cpu_max = 0.0
      if batch_start is Some(_) {
        for slot in 0..<count {
          let child_cpu = output.get_double(slot, offset=8)
          child_cpu_sum += child_cpu
          child_cpu_max = child_cpu_max.max(child_cpu)
        }
      }
      let replay_start = if batch_start is Some(_) {
        Some(@bench.monotonic_clock_start())
      } else {
        None
      }
      for slot in 0..<count {
        let first = (start + slot) * step
        let end = first + (node_count - first).min(step)
        read_guidance_chunk(scan, results, first, end, output, slot)
      }
      if batch_start is Some(_) {
        let replay_elapsed = match replay_start {
          Some(start) => @bench.monotonic_clock_end(start)
          None => 0.0
        }
        let log_timing = (name : String, elapsed : Double) => {
          @base.Log::new(@base.LogInfo)
          .write("Stage timing: \{name} \{elapsed / 1000.0}ms")
          .flush()
        }
        log_timing("Guidance batch and wait", batch_elapsed)
        log_timing("Guidance child CPU sum", child_cpu_sum)
        let node_span = (count * step).min(node_count - start * step)
        if node_span > 0 {
          log_timing(
            "Guidance child CPU per node",
            child_cpu_sum / node_span.to_double(),
          )
        }
        log_timing(
          "Guidance estimated idle and scheduling",
          (batch_elapsed - child_cpu_max).max(0.0),
        )
        log_timing("Guidance ordered replay", replay_elapsed)
      }
      continue start + count
    }
  } catch {
    @base.Exception(_) as err => raise err
    err => raise @base.exception("could not annotate guidance ranges: \{err}")
  }
}
