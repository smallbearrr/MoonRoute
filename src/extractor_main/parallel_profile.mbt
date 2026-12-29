// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/extractor.cpp

///|
/// An element evaluator whose only observable effects are the returned way
/// results (in input order) and obstacle insertions (in callback order).
/// It runs in a child with a private copy of the initialized scripting state.
pub struct BlockProfile {
  priv result_capacity : Int32
  priv on_stats : (@osmium.PbfTransformStats) -> Unit
  priv evaluate : (@osmium.Buffer) -> (
    Array[@profile_api.ExtractionWay],
    Array[(Int64, @osm_ext.Obstacle)],
  ) raise
}

///|
const FUSED_PBF_RESULT_CAPACITY : Int32 = 4 * 1024 * 1024

///|
pub fn BlockProfile::new(
  evaluate : (@osmium.Buffer) -> (
    Array[@profile_api.ExtractionWay],
    Array[(Int64, @osm_ext.Obstacle)],
  ) raise,
) -> Self {
  { evaluate, result_capacity: FUSED_PBF_RESULT_CAPACITY, on_stats: _ => (), }
}

///|
/// Builds a PBF-safe block evaluator with a fixed bounded result slot.
pub fn BlockProfile::new_with_result_capacity(
  evaluate : (@osmium.Buffer) -> (
    Array[@profile_api.ExtractionWay],
    Array[(Int64, @osm_ext.Obstacle)],
  ) raise,
  result_capacity : Int32,
  on_stats~ : (@osmium.PbfTransformStats) -> Unit = _ => (),
) -> Self {
  {
    evaluate,
    result_capacity: result_capacity.min(FUSED_PBF_RESULT_CAPACITY).max(1),
    on_stats,
  }
}

///|
// The car profile's Monaco fixture peaks at about 2.54 MiB per block.
// Larger results can still be evaluated in the parent.
const BLOCK_RESULT_CAPACITY : Int32 = 3 * 1024 * 1024

///|
// Length, profile time, encode/write time and completed-worker marker.
const BLOCK_RESULT_HEADER : Int32 = 24

///|
const PBF_BATCH_BLOCKS : UInt32 = 32

///|
const PBF_BATCH_ENTITIES : Int32 = 128 * 1024

///|
priv struct PbfBatch {
  blocks : Array[@osmium.Buffer]
  jobs : Array[Int32]
}

///|
#derive(Default)
priv struct BlockProfileTiming {
  mut pre_read_us : Double
  mut prepare_us : Double
  mut worker_encode_write_sum_us : Double
  mut slot_read_decode_us : Double
  mut results_rebuild_us : Double
  mut relation_obstacle_us : Double
  mut callbacks_us : Double
  mut parent_profile_us : Double
  mut join_us : Double
  mut batches : Int32
  mut blocks : Int32
  mut entities : Int64
  mut worker_attempts : Int32
  mut worker_results : Int32
  mut completed_workers : Int32
  mut parent_fallbacks : Int32
}

///|
fn block_profile_clock(enabled : Bool) -> @bench.Timestamp? {
  if enabled {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
}

///|
fn read_pbf_batch(
  read : () -> @osmium.Buffer? raise,
  batch_size : Int32,
) -> PbfBatch raise {
  let blocks = []
  let jobs = []
  let mut entities = 0
  // Allow a large first block to be paired with one more block so workers
  // can still run concurrently. The block limit also bounds small batches.
  while blocks.length() < batch_size &&
        (entities < PBF_BATCH_ENTITIES || blocks.length() == 1) {
    guard read() is Some(block) else { break }
    for item in block.iter() {
      if item is Way(_) || (item is Node(node) && node.tags.size() > 0) {
        jobs.push(blocks.length())
        break
      }
    }
    entities += block.len()
    blocks.push(block)
    // Stream leading node-only or relation-only blocks through the parent
    // without retaining a batch of decoded objects.
    if jobs.is_empty() {
      break
    }
  }
  { blocks, jobs, }
}

///|
fn process_pbf_blocks(
  read : () -> @osmium.Buffer? raise,
  workers : UInt32,
  profile : BlockProfile,
  state : @profile_api.ScriptingEnvironmentState,
  prepare : (@osmium.Buffer) -> Unit raise,
  process : (@profile_api.ScriptingResults) -> Unit raise,
  consume : (@profile_api.ScriptingResults) -> Unit raise,
  profile_lua_microseconds : Ref[Double]?,
  profile_merge_microseconds : Ref[Double]?,
) -> Unit raise {
  let diagnose = @sys.fs_getenv("MOONROUTE_PBF_TIMING") is Some("1")
  let timing : BlockProfileTiming? = if diagnose {
    Some(Default::default())
  } else {
    None
  }
  let single_worker = diagnose &&
    @sys.fs_getenv("MOONROUTE_PBF_SINGLE_WORKER") is Some("1")
  let legacy_decode = diagnose &&
    @sys.fs_getenv("MOONROUTE_PBF_LEGACY_BLOCK_DECODE") is Some("1")
  // Bound the number of decoded buffers and shared result storage in flight.
  let batch_size = (workers.min(PBF_BATCH_BLOCKS) * 2U)
    .min(PBF_BATCH_BLOCKS)
    .reinterpret_as_int()
  fn read_next() -> PbfBatch raise {
    let start = block_profile_clock(diagnose)
    let batch = read_pbf_batch(read, batch_size)
    if start is Some(start) && timing is Some(timing) {
      timing.pre_read_us += @bench.monotonic_clock_end(start)
    }
    batch
  }
  let mut replayed = 0
  for batch = read_next(); !batch.blocks.is_empty(); {
    if timing is Some(timing) {
      timing.batches += 1
      timing.blocks += batch.blocks.length()
      for block in batch.blocks {
        timing.entities += block.len().to_int64()
      }
    }
    let start = block_profile_clock(diagnose)
    for block in batch.blocks {
      prepare(block)
    }
    if start is Some(start) && timing is Some(timing) {
      timing.prepare_us += @bench.monotonic_clock_end(start)
    }
    let (count, next) = process_pbf_batch(
      batch,
      workers,
      profile,
      state,
      process,
      consume,
      read_next,
      profile_lua_microseconds,
      profile_merge_microseconds,
      timing~,
      single_worker~,
      legacy_decode~,
    )
    replayed += count
    continue next
  }
  if timing is Some(timing) {
    @base.Log::new(@base.LogInfo)
    .write(
      "PBF block profile timing batches=\{timing.batches} blocks=\{timing.blocks} entities=\{timing.entities} worker_attempts=\{timing.worker_attempts} worker_results=\{timing.worker_results} completed_workers=\{timing.completed_workers} parent_fallbacks=\{timing.parent_fallbacks} pre_read_us=\{timing.pre_read_us} prepare_us=\{timing.prepare_us} worker_encode_write_sum_us=\{timing.worker_encode_write_sum_us} slot_read_decode_us=\{timing.slot_read_decode_us} results_rebuild_us=\{timing.results_rebuild_us} relation_obstacle_us=\{timing.relation_obstacle_us} callbacks_us=\{timing.callbacks_us} parent_profile_us=\{timing.parent_profile_us} join_us=\{timing.join_us}",
    )
    .flush()
  }
  if replayed > 0 {
    @base.Log::new(@base.LogDebug)
    .write(
      "Replayed \{replayed} PBF blocks with Lua results from child processes",
    )
    .flush()
  }
}

///|
fn process_pbf_batch(
  batch : PbfBatch,
  workers : UInt32,
  profile : BlockProfile,
  state : @profile_api.ScriptingEnvironmentState,
  process : (@profile_api.ScriptingResults) -> Unit raise,
  consume : (@profile_api.ScriptingResults) -> Unit raise,
  read_next : () -> PbfBatch raise,
  profile_lua_microseconds : Ref[Double]?,
  profile_merge_microseconds : Ref[Double]?,
  timing~ : BlockProfileTiming? = None,
  single_worker~ : Bool = false,
  legacy_decode~ : Bool = false,
) -> (Int32, PbfBatch) raise {
  let count = batch.jobs.length()
  let capacity = BLOCK_RESULT_CAPACITY
  let diagnose = timing is Some(_)
  // Fork-join runs in the parent with one lane. For the diagnostic arm,
  // reserve a second lane that exits without evaluating any blocks.
  let dispatch = count > 1 && workers > 1U
  let shared = if dispatch {
    Some(@sys.ForkJoinBuffer::new(count, BLOCK_RESULT_HEADER + capacity)) catch {
      _ => None
    }
  } else {
    None
  }
  fn consume_results(results : @profile_api.ScriptingResults) -> Unit raise {
    let start = block_profile_clock(diagnose)
    consume(results)
    if start is Some(start) && timing is Some(timing) {
      timing.callbacks_us += @bench.monotonic_clock_end(start)
    }
  }
  fn process_in_parent(block : @osmium.Buffer) -> Unit raise {
    let start = block_profile_clock(diagnose)
    let results = @profile_api.ScriptingResults::new(osmium_buffer=block)
    process(results)
    if start is Some(start) && timing is Some(timing) {
      timing.parent_profile_us += @bench.monotonic_clock_end(start)
    }
    consume_results(results)
  }
  guard shared is Some(output) else {
    if timing is Some(timing) && dispatch {
      timing.parent_fallbacks += count
    }
    for block in batch.blocks {
      process_in_parent(block)
    }
    return (0, read_next())
  }
  defer output.close()
  let parent_pid = @sys.shm_process_id()
  let worker_count = if single_worker {
    2
  } else {
    workers.min(count.reinterpret_as_uint()).reinterpret_as_int()
  }
  if timing is Some(timing) {
    timing.worker_attempts += count
  }
  let handle = @sys.fork_join_start(
    count,
    output,
    workers=worker_count,
    clear=false,
    (first, last, shared) => {
      // On fork failure the primitive retries in the parent. Let the normal
      // path do that work, preserving the parent's Lua state and diagnostics.
      if @sys.shm_process_id() != parent_pid && (!single_worker || first == 0) {
        let end = if single_worker { count } else { last }
        let mut worker_lua_microseconds = 0.0
        let mut encode_write_us = 0.0
        for index in first..<end {
          let evaluated = try {
            let block = batch.blocks[batch.jobs[index]]
            let timer = block_profile_clock(profile_lua_microseconds is Some(_))
            let (ways, obstacles) = (profile.evaluate)(block)
            if timer is Some(started) {
              worker_lua_microseconds += @bench.monotonic_clock_end(started)
            }
            Some((ways, obstacles))
          } catch {
            _ => None
          }
          if evaluated is Some((ways, obstacles)) {
            let start = block_profile_clock(diagnose)
            if encode_block_results(ways, obstacles, capacity) is Some(bytes) &&
              bytes.length() <= capacity {
              shared.set_bytes(index, BLOCK_RESULT_HEADER, bytes)
              shared.set_int(index, bytes.length())
            }
            if start is Some(start) {
              encode_write_us += @bench.monotonic_clock_end(start)
            }
          }
        }
        if profile_lua_microseconds is Some(_) {
          shared.set_double(first, worker_lua_microseconds, offset=4)
        }
        if diagnose {
          shared.set_double(first, encode_write_us, offset=12)
          shared.set_int(first, 1, offset=20)
        }
      }
    },
  )
  // Reading can fail while workers are active. Hold that error until the
  // current batch is joined and consumed in file order.
  let next = Ok(read_next()) catch { error => Err(error) }
  let join_start = block_profile_clock(diagnose)
  handle.wait()
  if join_start is Some(start) && timing is Some(timing) {
    timing.join_us += @bench.monotonic_clock_end(start)
  }
  let merge_start = block_profile_clock(profile_merge_microseconds is Some(_))
  let mut replayed = 0
  let mut longest_worker_lua_microseconds = 0.0
  for index in 0..<count {
    if profile_lua_microseconds is Some(_) {
      longest_worker_lua_microseconds = longest_worker_lua_microseconds.max(
        output.get_double(index, offset=4),
      )
    }
    if timing is Some(timing) && output.get_int(index, offset=20) == 1 {
      timing.completed_workers += 1
      timing.worker_encode_write_sum_us += output.get_double(index, offset=12)
    }
  }
  if profile_lua_microseconds is Some(total) {
    total.val += longest_worker_lua_microseconds
  }
  let mut slot = 0
  for index, block in batch.blocks {
    if batch.jobs.get(slot) != Some(index) {
      process_in_parent(block)
      continue
    }
    let result_slot = slot
    slot += 1
    let decode_start = block_profile_clock(diagnose)
    let length = output.get_int(result_slot)
    if length == 0 {
      if decode_start is Some(start) && timing is Some(timing) {
        timing.slot_read_decode_us += @bench.monotonic_clock_end(start)
        timing.parent_fallbacks += 1
      }
      process_in_parent(block)
      continue
    }
    let bytes = output.get_bytes(result_slot, BLOCK_RESULT_HEADER, length)
    let (ways, obstacles) = if legacy_decode {
      decode_block_results(bytes)
    } else {
      decode_block_result_view(bytes)
    }
    if decode_start is Some(start) && timing is Some(timing) {
      timing.slot_read_decode_us += @bench.monotonic_clock_end(start)
      timing.worker_results += 1
    }
    let rebuild_start = block_profile_clock(diagnose)
    let results = @profile_api.ScriptingResults::new(osmium_buffer=block)
    let relations = @osmium.Buffer::new()
    let empty_node_result = @profile_api.ExtractionNode::new()
    let mut way_index = 0
    for item in block.iter() {
      match item {
        Node(node) => results.resulting_nodes.push((node, empty_node_result))
        Way(way) => {
          guard way_index < ways.length() else {
            raise @base.exception("missing PBF block way result")
          }
          results.resulting_ways.push((way, ways[way_index]))
          way_index += 1
        }
        Relation(_) => ignore(relations.push(item))
        _ => ()
      }
    }
    guard way_index == ways.length() else {
      raise @base.exception("unexpected PBF block way result")
    }
    if rebuild_start is Some(start) && timing is Some(timing) {
      timing.results_rebuild_us += @bench.monotonic_clock_end(start)
    }
    let relation_start = block_profile_clock(diagnose)
    for (id, obstacle) in obstacles {
      state.obstacle_map.emplace_osm(
        @base.to_alias(id.reinterpret_as_uint64()),
        obstacle,
      )
    }
    if relations.len() > 0 {
      results.osmium_buffer = Some(relations)
      process(results)
      results.osmium_buffer = Some(block)
    }
    if relation_start is Some(start) && timing is Some(timing) {
      timing.relation_obstacle_us += @bench.monotonic_clock_end(start)
    }
    consume_results(results)
    if !ways.is_empty() || !obstacles.is_empty() {
      replayed += 1
    }
  }
  match next {
    Ok(batch) => {
      if merge_start is Some(start) && profile_merge_microseconds is Some(total) {
        total.val += @bench.monotonic_clock_end(start)
      }
      (replayed, batch)
    }
    Err(error) => raise error
  }
}

///|
priv struct BlockResultReader {
  bytes : Bytes
  mut position : Int32
}

///|
fn BlockResultReader::take(self : Self, width : Int32) -> Int32 raise {
  let offset = self.position
  guard width >= 0 && width <= self.bytes.length() - offset else {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      "<buffer>",
    )
  }
  self.position += width
  offset
}

///|
fn BlockResultReader::read_count(self : Self, min_width : Int32) -> Int32 raise {
  let count = self.bytes
    .unsafe_read_uint32_le(self.take(4))
    .reinterpret_as_int()
  guard count >= 0 && count <= (self.bytes.length() - self.position) / min_width else {
    raise @base.exception("invalid PBF block result count")
  }
  count
}

///|
fn BlockResultReader::read_string(self : Self) -> String raise {
  let width = self.bytes
    .unsafe_read_uint32_le(self.take(4))
    .reinterpret_as_int()
  let start = self.take(width)
  @utf8.decode(self.bytes[start:self.position])
}

///|
fn BlockResultReader::read_classes(self : Self) -> Map[String, Bool] raise {
  let classes = Map([])
  let count = self.read_count(5)
  for _ in 0..<count {
    let name = self.read_string()
    classes[name] = self.bytes[self.take(1)] != 0
  }
  classes
}

///|
// Read the same records as write_way_result using one bounds check per
// fixed-width section, and decode strings directly from their payload views.
fn BlockResultReader::read_way(self : Self) -> @profile_api.ExtractionWay raise {
  let bytes = self.bytes
  let numbers = self.take(48)
  let name = self.read_string()
  let forward_ref = self.read_string()
  let backward_ref = self.read_string()
  let pronunciation = self.read_string()
  let destinations = self.read_string()
  let exits = self.read_string()
  let turn_lanes_forward = self.read_string()
  let turn_lanes_backward = self.read_string()
  let forward_classes = self.read_classes()
  let backward_classes = self.read_classes()
  let modes = self.take(8)
  let flags = bytes.unsafe_read_uint16_le(modes + 6).to_int()
  fn flag(index : Int32) -> Bool {
    (flags & (1 << index)) != 0
  }
  {
    forward_speed: bytes.unsafe_read_uint64_le(numbers).reinterpret_as_double(),
    backward_speed: bytes
    .unsafe_read_uint64_le(numbers + 8)
    .reinterpret_as_double(),
    forward_rate: bytes
    .unsafe_read_uint64_le(numbers + 16)
    .reinterpret_as_double(),
    backward_rate: bytes
    .unsafe_read_uint64_le(numbers + 24)
    .reinterpret_as_double(),
    duration: bytes.unsafe_read_uint64_le(numbers + 32).reinterpret_as_double(),
    weight: bytes.unsafe_read_uint64_le(numbers + 40).reinterpret_as_double(),
    name,
    forward_ref,
    backward_ref,
    pronunciation,
    destinations,
    exits,
    turn_lanes_forward,
    turn_lanes_backward,
    forward_classes,
    backward_classes,
    forward_travel_mode: bytes[modes],
    backward_travel_mode: bytes[modes + 1],
    highway_turn_classification: bytes[modes + 2],
    access_turn_classification: bytes[modes + 3],
    road_classification: @model.RoadClassification::with_values(
      flag(0),
      flag(1),
      flag(2),
      bytes[modes + 4],
      bytes[modes + 5],
    ),
    roundabout: flag(3),
    circular: flag(4),
    is_startpoint: flag(5),
    forward_restricted: flag(6),
    backward_restricted: flag(7),
    is_left_hand_driving: flag(8),
  }
}

///|
fn decode_block_result_view(
  bytes : Bytes,
) -> (Array[@profile_api.ExtractionWay], Array[(Int64, @osm_ext.Obstacle)]) raise {
  let reader = BlockResultReader::{ bytes, position: 0, }
  let obstacle_count = reader.read_count(21)
  let obstacles = Array(capacity=obstacle_count)
  for _ in 0..<obstacle_count {
    let start = reader.take(21)
    let id = bytes.unsafe_read_uint64_le(start).reinterpret_as_int64()
    let kind_code = bytes.unsafe_read_uint32_le(start + 8).reinterpret_as_int()
    let kind = match kind_code {
      0x01C0 => @osm_ext.Type::Turning
      0x01C1 => @osm_ext.Type::Incompressible
      0xFFFF => @osm_ext.Type::All
      _ => {
        let combined = @osm_ext.Type::Combined(kind_code.to_uint16())
        for (_, candidate) in @osm_ext.enum_type_initializer_list {
          if kind_code < 0x10000 && candidate.or(None) == combined {
            break candidate
          }
        } nobreak {
          combined
        }
      }
    }
    let direction : @osm_ext.Direction = match bytes[start + 12] {
      0 => None
      1 => Forward
      2 => Backward
      3 => Both
      _ => raise @base.exception("invalid PBF block obstacle direction")
    }
    let duration = Float::reinterpret_from_uint(
      bytes.unsafe_read_uint32_le(start + 13),
    )
    let weight = Float::reinterpret_from_uint(
      bytes.unsafe_read_uint32_le(start + 17),
    )
    obstacles.push(
      (id, @osm_ext.Obstacle::new(kind, direction~, duration~, weight~)),
    )
  }
  let way_count = reader.read_count(96)
  let ways = Array(capacity=way_count)
  for _ in 0..<way_count {
    ways.push(reader.read_way())
  }
  guard reader.position == bytes.length() else {
    raise @base.exception("unexpected PBF block result size")
  }
  (ways, obstacles)
}
