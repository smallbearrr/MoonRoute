// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/extractor/extractor.cpp

///|
/// An element evaluator whose only observable effects are the returned way
/// results (in input order) and obstacle insertions (in callback order).
/// It runs in a child with a private copy of the initialized scripting state.
pub struct BlockProfile {
  priv evaluate : (@osmium.Buffer) -> (
    Array[@profile_api.ExtractionWay],
    Array[(Int64, @osm_ext.Obstacle)],
  ) raise
}

///|
pub fn BlockProfile::new(
  evaluate : (@osmium.Buffer) -> (
    Array[@profile_api.ExtractionWay],
    Array[(Int64, @osm_ext.Obstacle)],
  ) raise,
) -> Self {
  { evaluate, }
}

///|
const BLOCK_RESULT_CAPACITY : Int32 = 4 * 1024 * 1024

///|
const PBF_BATCH_BLOCKS : UInt32 = 64

///|
fn process_pbf_blocks(
  reader : @osmium.Reader,
  workers : UInt32,
  profile : BlockProfile,
  state : @profile_api.ScriptingEnvironmentState,
  prepare : (@osmium.Buffer) -> Unit raise,
  process : (@profile_api.ScriptingResults) -> Unit raise,
  consume : (@profile_api.ScriptingResults) -> Unit raise,
) -> Unit raise {
  // Bound the number of decoded buffers and shared result storage in flight.
  let batch_size = (workers.min(PBF_BATCH_BLOCKS) * 2U)
    .min(PBF_BATCH_BLOCKS)
    .reinterpret_as_int()
  let blocks : Array[@osmium.Buffer] = []
  let mut replayed = 0
  while reader.read() is Some(block) {
    prepare(block)
    blocks.push(block)
    if blocks.length() == batch_size {
      replayed += process_pbf_batch(
        blocks[:],
        workers,
        profile,
        state,
        process,
        consume,
      )
      blocks.clear()
    }
  }
  replayed += process_pbf_batch(
    blocks[:],
    workers,
    profile,
    state,
    process,
    consume,
  )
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
  blocks : ArrayView[@osmium.Buffer],
  workers : UInt32,
  profile : BlockProfile,
  state : @profile_api.ScriptingEnvironmentState,
  process : (@profile_api.ScriptingResults) -> Unit raise,
  consume : (@profile_api.ScriptingResults) -> Unit raise,
) -> Int32 raise {
  let count = blocks.length()
  let shared = if count > 1 {
    Some(@sys.ForkJoinBuffer::new(count, 4 + BLOCK_RESULT_CAPACITY)) catch {
      _ => None
    }
  } else {
    None
  }
  guard shared is Some(output) else {
    for block in blocks {
      let results = @profile_api.ScriptingResults::new(osmium_buffer=block)
      process(results)
      consume(results)
    }
    return 0
  }
  defer output.close()
  let parent_pid = @sys.shm_process_id()
  let worker_count = workers
    .min(count.reinterpret_as_uint())
    .reinterpret_as_int()
  @sys.fork_join(count, output, workers=worker_count, (start, end, shared) => {
    // On fork failure the primitive retries in the parent. Let the normal
    // path do that work, preserving the parent's Lua state and diagnostics.
    if @sys.shm_process_id() != parent_pid {
      for index in start..<end {
        let bytes = try {
          let (ways, obstacles) = (profile.evaluate)(blocks[index])
          encode_block_results(ways, obstacles, BLOCK_RESULT_CAPACITY)
        } catch {
          _ => break
        }
        if bytes is Some(bytes) {
          shared.set_bytes(index, 4, bytes)
          shared.set_int(index, bytes.length())
        }
      }
    }
  })
  let mut replayed = 0
  for index, block in blocks {
    let length = output.get_int(index)
    if length == 0 {
      let results = @profile_api.ScriptingResults::new(osmium_buffer=block)
      process(results)
      consume(results)
      continue
    }
    let (ways, obstacles) = decode_block_results(
      output.get_bytes(index, 4, length),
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
  replayed
}
