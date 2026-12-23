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
const PBF_BATCH_BLOCKS : UInt32 = 32

///|
const PBF_BATCH_ENTITIES : Int32 = 128 * 1024

///|
priv struct PbfBatch {
  blocks : Array[@osmium.Buffer]
  jobs : Array[Int32]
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
  // Bound the number of decoded buffers and shared result storage in flight.
  let batch_size = (workers.min(PBF_BATCH_BLOCKS) * 2U)
    .min(PBF_BATCH_BLOCKS)
    .reinterpret_as_int()
  let mut replayed = 0
  for batch = read_pbf_batch(read, batch_size); !batch.blocks.is_empty(); {
    for block in batch.blocks {
      prepare(block)
    }
    let (count, next) = process_pbf_batch(
      batch,
      workers,
      profile,
      state,
      process,
      consume,
      () => read_pbf_batch(read, batch_size),
      profile_lua_microseconds,
      profile_merge_microseconds,
    )
    replayed += count
    continue next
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
) -> (Int32, PbfBatch) raise {
  let count = batch.jobs.length()
  let shared = if count > 1 && workers > 1U {
    Some(@sys.ForkJoinBuffer::new(count, 12 + BLOCK_RESULT_CAPACITY)) catch {
      _ => None
    }
  } else {
    None
  }
  fn process_in_parent(block : @osmium.Buffer) -> Unit raise {
    let results = @profile_api.ScriptingResults::new(osmium_buffer=block)
    process(results)
    consume(results)
  }
  guard shared is Some(output) else {
    for block in batch.blocks {
      process_in_parent(block)
    }
    return (0, read_next())
  }
  defer output.close()
  let parent_pid = @sys.shm_process_id()
  let worker_count = workers
    .min(count.reinterpret_as_uint())
    .reinterpret_as_int()
  let handle = @sys.fork_join_start(
    count,
    output,
    workers=worker_count,
    clear=false,
    (start, end, shared) => {
      // On fork failure the primitive retries in the parent. Let the normal
      // path do that work, preserving the parent's Lua state and diagnostics.
      if @sys.shm_process_id() != parent_pid {
        let mut worker_lua_microseconds = 0.0
        for index in start..<end {
          let bytes = try {
            let block = batch.blocks[batch.jobs[index]]
            let timer = if profile_lua_microseconds is Some(_) {
              Some(@bench.monotonic_clock_start())
            } else {
              None
            }
            let (ways, obstacles) = (profile.evaluate)(block)
            if timer is Some(started) {
              worker_lua_microseconds += @bench.monotonic_clock_end(started)
            }
            encode_block_results(ways, obstacles, BLOCK_RESULT_CAPACITY)
          } catch {
            _ => None
          }
          if bytes is Some(bytes) {
            shared.set_bytes(index, 12, bytes)
            shared.set_int(index, bytes.length())
          }
        }
        if end > start && profile_lua_microseconds is Some(_) {
          shared.set_double(start, worker_lua_microseconds, offset=4)
        }
      }
    },
  )
  // Reading can fail while workers are active. Hold that error until the
  // current batch is joined and consumed in file order.
  let next = Ok(read_next()) catch { error => Err(error) }
  handle.wait()
  let merge_start = if profile_merge_microseconds is Some(_) {
    Some(@bench.monotonic_clock_start())
  } else {
    None
  }
  let mut replayed = 0
  let mut longest_worker_lua_microseconds = 0.0
  for index in 0..<count {
    longest_worker_lua_microseconds = longest_worker_lua_microseconds.max(
      output.get_double(index, offset=4),
    )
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
    let length = output.get_int(result_slot)
    if length == 0 {
      process_in_parent(block)
      continue
    }
    let (ways, obstacles) = decode_block_results(
      output.get_bytes(result_slot, 12, length),
    )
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
    consume(results)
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
