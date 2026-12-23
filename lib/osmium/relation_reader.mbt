// MoonRoute infrastructure, no OSRM source.

///|
/// Visits relation buffers in file order. For PBF, workers identify the blobs
/// that need to be decoded in the parent. Files may interleave entity types.
pub fn for_each_relation_buffer(
  source : &ByteSource,
  workers~ : UInt32,
  read_meta~ : Bool,
  consume : (Buffer) -> Unit raise,
) -> Unit raise {
  let reader = Reader::new(source, entities=EntityBits::relation(), read_meta~)
  defer reader.close()
  if workers > 1U &&
    @sys.shm_process_id() > 0 &&
    reader.decoder is Some(PbfDecoder(stream)) {
    stream.for_each_relation_buffer(
      workers.min(8U).reinterpret_as_int(),
      consume,
    )
  } else {
    while reader.read() is Some(buffer) {
      consume(buffer)
    }
  }
}

///|
fn PbfStream::for_each_relation_buffer(
  self : PbfStream,
  workers : Int32,
  consume : (Buffer) -> Unit raise,
) -> Unit raise {
  let mut batch : Array[PbfBlob] = []
  let mut bytes = 0
  while true {
    let next = Ok(self.read_blob("OSMData")) catch { error => Err(error) }
    match next {
      Ok(Some(blob)) => {
        batch.push(blob)
        bytes += blob.bytes.length()
        if batch.length() == 64 || bytes >= 16 * 1024 * 1024 {
          self.consume_relation_batch(batch[:], workers, consume)
          batch = []
          bytes = 0
        }
      }
      end => {
        self.consume_relation_batch(batch[:], workers, consume)
        if end is Err(error) {
          raise error
        }
        return
      }
    }
  }
}

///|
fn PbfStream::consume_relation_batch(
  self : PbfStream,
  batch : ArrayView[PbfBlob],
  workers : Int32,
  consume : (Buffer) -> Unit raise,
) -> Unit raise {
  let output = if batch.length() > 1 {
    Some(@sys.ForkJoinBuffer::new(batch.length(), 4)) catch {
      _ => None
    }
  } else {
    None
  }
  fn decode(index : Int32) -> Buffer raise OsmError {
    batch[index].decode(self.entities, self.read_meta)
  }
  fn consume_blob(index : Int32) -> Unit raise {
    let buffer = decode(index)
    if buffer.len() > 0 {
      consume(buffer)
    }
  }
  guard output is Some(output) else {
    for index in 0..<batch.length() {
      consume_blob(index)
    }
    return
  }
  defer output.close()
  let parent = @sys.shm_process_id()
  @sys.fork_join(batch.length(), output, workers~, (start, end, shared) => {
    if @sys.shm_process_id() != parent {
      for index in start..<end {
        let empty = (decode(index).len() == 0) catch { _ => false }
        // Leave errors for the ordered reader so it raises the original
        // diagnostic. A fork failure also leaves the slots zero-filled.
        if empty {
          shared.set_int(index, 1)
        }
      }
    }
  })
  for index in 0..<batch.length() {
    if output.get_int(index) == 0 {
      consume_blob(index)
    }
  }
}

///|
/// Every data blob counts once as a worker result, normal serial block,
/// parallel fallback, or empty block. Worker attempts and capacity failures
/// describe the parallel work independently of its final outcome.
pub(all) struct PbfTransformStats {
  mut blob_count : Int32
  mut batch_count : Int32
  mut worker_attempts : Int32
  mut worker_results : Int32
  mut parent_fallbacks : Int32
  mut serial_blocks : Int32
  mut empty_blocks : Int32
  mut capacity_failures : Int32
}

///|
const PBF_TRANSFORM_BATCH_BLOBS : Int32 = 32

///|
const PBF_TRANSFORM_BATCH_BYTES : Int32 = 16 * 1024 * 1024

///|
// Bound the whole shared mapping including result headers and attempt markers.
const PBF_TRANSFORM_OUTPUT_BUDGET : Int32 = 129 * 1024 * 1024

///|
/// Decodes bounded groups of compressed PBF data blobs in workers and
/// consumes successful transformed payloads in file order. The transform
/// must be side-effect-free except for its return value. Return None for a
/// capacity failure. A consumer returning false must leave replay state
/// untouched so the original block can be decoded and consumed in the parent.
pub fn for_each_pbf_transformed(
  source : &ByteSource,
  workers~ : UInt32,
  read_meta~ : Bool,
  result_capacity~ : Int32,
  transform : (Buffer) -> Bytes? raise,
  consume : (Bytes) -> Bool raise,
  fallback : (Buffer) -> Unit raise,
) -> PbfTransformStats raise {
  guard result_capacity > 0 && result_capacity <= MAX_BLOB_SIZE else {
    raise OsmError("PBF transform result capacity outside 1..33554432")
  }
  let (_, stream) = PbfStream::open(
    { source, pending: b""[:], },
    EntityBits::all(),
    read_meta,
  )
  let worker_count = workers.min(8U).reinterpret_as_int()
  let diagnose = @sys.fs_getenv("MOONROUTE_PBF_TIMING") is Some("1")
  let batch_limit = (PBF_TRANSFORM_OUTPUT_BUDGET / (result_capacity + 12)).min(
    PBF_TRANSFORM_BATCH_BLOBS,
  )
  let stats : PbfTransformStats = {
    blob_count: 0,
    batch_count: 0,
    worker_attempts: 0,
    worker_results: 0,
    parent_fallbacks: 0,
    serial_blocks: 0,
    empty_blocks: 0,
    capacity_failures: 0,
  }
  let mut batch : Array[PbfBlob] = []
  let mut bytes = 0
  fn flush() -> Unit raise {
    if !batch.is_empty() {
      let timing = if diagnose { Some(PbfBatchTiming::new()) } else { None }
      let before = if diagnose {
        (
          stats.worker_attempts,
          stats.worker_results,
          stats.parent_fallbacks,
          stats.serial_blocks,
          stats.empty_blocks,
          stats.capacity_failures,
        )
      } else {
        (0, 0, 0, 0, 0, 0)
      }
      stream.consume_transformed_batch(
        batch[:],
        worker_count,
        result_capacity,
        transform,
        consume,
        fallback,
        stats,
        timing,
      )
      if timing is Some(timing) {
        let (attempts, results, fallback_count, serial, empty, capacity) = before
        pbf_timing_line(
          "PBF batch timing batch=\{stats.batch_count} blobs=\{batch.length()} input_bytes=\{bytes} output_bytes=\{timing.output_bytes} alloc_us=\{timing.allocate_us} launch_us=\{timing.start_us} wait_us=\{timing.wait_us} slot_read_us=\{timing.read_us} replay_us=\{timing.replay_us} fallback_us=\{timing.fallback_us} attempts=\{stats.worker_attempts - attempts} results=\{stats.worker_results - results} fallbacks=\{stats.parent_fallbacks - fallback_count} serial=\{stats.serial_blocks - serial} empty=\{stats.empty_blocks - empty} capacity=\{stats.capacity_failures - capacity}",
        )
      }
      batch = []
      bytes = 0
    }
  }
  while true {
    let next = Ok(stream.read_blob("OSMData")) catch { error => Err(error) }
    match next {
      Ok(Some(blob)) => {
        let blob_bytes = blob.bytes.length()
        if blob_bytes > PBF_TRANSFORM_BATCH_BYTES - bytes {
          flush()
        }
        batch.push(blob)
        bytes += blob_bytes
        if batch.length() == batch_limit || bytes >= PBF_TRANSFORM_BATCH_BYTES {
          flush()
        }
      }
      end => {
        // A framing error follows every already-read blob. Replay the
        // prefix first so an earlier decode or callback error takes priority.
        flush()
        if end is Err(error) {
          raise error
        }
        return stats
      }
    }
  } nobreak {
    stats
  }
}

///|
const PBF_RESULT_WRITTEN : Int32 = 1

///|
const PBF_RESULT_EMPTY : Int32 = 2

///|
fn PbfStream::consume_transformed_batch(
  self : PbfStream,
  batch : ArrayView[PbfBlob],
  workers : Int32,
  result_capacity : Int32,
  transform : (Buffer) -> Bytes? raise,
  consume : (Bytes) -> Bool raise,
  fallback : (Buffer) -> Unit raise,
  stats : PbfTransformStats,
  timing : PbfBatchTiming?,
) -> Unit raise {
  stats.blob_count += batch.length()
  stats.batch_count += 1
  fn decode(index : Int32) -> Buffer raise OsmError {
    batch[index].decode(self.entities, self.read_meta)
  }
  fn replay_original(index : Int32, parallel : Bool) -> Unit raise {
    let clock = timing.map(_ => @bench.monotonic_clock_start())
    let block = decode(index)
    if block.len() == 0 {
      stats.empty_blocks += 1
    } else {
      fallback(block)
      if parallel {
        stats.parent_fallbacks += 1
      } else {
        stats.serial_blocks += 1
      }
    }
    if timing is Some(timing) && clock is Some(clock) {
      timing.fallback_us += @bench.monotonic_clock_end(clock)
    }
  }
  let parent = @sys.shm_process_id()
  if workers <= 1 || batch.length() == 1 || parent <= 0 {
    for index in 0..<batch.length() {
      replay_original(index, false)
    }
    return
  }
  let allocation = timing.map(_ => @bench.monotonic_clock_start())
  let shared = @sys.ForkJoinBuffer::new(batch.length(), result_capacity + 8) catch {
    _ => {
      for index in 0..<batch.length() {
        replay_original(index, true)
      }
      return
    }
  }
  defer shared.close()
  // Keep attempts outside the result mapping because fork-join clears
  // failed results when a child exits early or a launch is incomplete.
  let attempts = @sys.ForkJoinBuffer::new(batch.length(), 4) catch {
    _ => {
      for index in 0..<batch.length() {
        replay_original(index, true)
      }
      return
    }
  }
  defer attempts.close()
  let worker_timing = if timing is Some(_) &&
    batch.length() <=
    PBF_TRANSFORM_OUTPUT_BUDGET /
    (result_capacity + 12 + PBF_WORKER_TIMING_STRIDE) {
    Some(@sys.ForkJoinBuffer::new(batch.length(), PBF_WORKER_TIMING_STRIDE)) catch {
      _ => None
    }
  } else {
    None
  }
  defer (if worker_timing is Some(metrics) {
    metrics.close() catch {
      _ => ()
    }
  })
  if timing is Some(timing) && allocation is Some(clock) {
    timing.allocate_us = @bench.monotonic_clock_end(clock)
  }
  let worker_results_available = try {
    let launch = timing.map(_ => @bench.monotonic_clock_start())
    let handle = @sys.fork_join_start(
      batch.length(),
      shared,
      workers~,
      clear=false,
      (start, end, output) => {
        if @sys.shm_process_id() != parent {
          let metrics = worker_timing.map(_ => PbfWorkerTiming::new())
          for index in start..<end {
            let decode_start = metrics.map(_ => @bench.monotonic_clock_start())
            let block = decode(index) catch {
              _ => {
                if metrics is Some(metrics) && decode_start is Some(clock) {
                  metrics.decode_us += @bench.monotonic_clock_end(clock)
                  metrics.input_bytes += batch[index].bytes.length().to_int64()
                  metrics.failed_decodes += 1
                }
                continue
              }
            }
            if metrics is Some(metrics) && decode_start is Some(clock) {
              metrics.decode_us += @bench.monotonic_clock_end(clock)
              metrics.input_bytes += batch[index].bytes.length().to_int64()
              metrics.entities += block.len().to_int64()
            }
            if block.len() == 0 {
              output.set_int(index, PBF_RESULT_EMPTY)
              continue
            }
            attempts.set_int(index, 1)
            let profile_start = metrics.map(_ => @bench.monotonic_clock_start())
            let encoded = transform(block) catch {
              _ => {
                if metrics is Some(metrics) && profile_start is Some(clock) {
                  metrics.transform_us += @bench.monotonic_clock_end(clock)
                }
                continue
              }
            }
            if metrics is Some(metrics) && profile_start is Some(clock) {
              metrics.transform_us += @bench.monotonic_clock_end(clock)
            }
            match encoded {
              Some(payload) if payload.length() <= result_capacity => {
                let write_start = metrics.map(_ => {
                  @bench.monotonic_clock_start()
                })
                output.set_bytes(index, 8, payload)
                output.set_int(index, payload.length(), offset=4)
                output.set_int(index, PBF_RESULT_WRITTEN)
                if metrics is Some(metrics) && write_start is Some(clock) {
                  metrics.write_us += @bench.monotonic_clock_end(clock)
                  metrics.output_bytes += payload.length().to_int64()
                }
              }
              _ => attempts.set_int(index, 2)
            }
          }
          if worker_timing is Some(output) && metrics is Some(metrics) {
            metrics.publish(output, start, end) catch {
              _ => ()
            }
          }
        }
      },
    )
    if timing is Some(timing) && launch is Some(clock) {
      timing.start_us = @bench.monotonic_clock_end(clock)
    }
    let wait = timing.map(_ => @bench.monotonic_clock_start())
    defer (if timing is Some(timing) && wait is Some(clock) {
      timing.wait_us = @bench.monotonic_clock_end(clock)
    })
    handle.wait()
    true
  } catch {
    _ => false
  }
  if worker_timing is Some(output) {
    report_pbf_workers(stats.batch_count, batch.length(), output) catch {
      _ => ()
    }
  }
  for index in 0..<batch.length() {
    let attempt = attempts.get_int(index)
    if attempt != 0 {
      stats.worker_attempts += 1
    }
    if attempt == 2 {
      stats.capacity_failures += 1
    }
    let status = if worker_results_available {
      shared.get_int(index)
    } else {
      0
    }
    match status {
      PBF_RESULT_EMPTY => stats.empty_blocks += 1
      PBF_RESULT_WRITTEN => {
        let read = timing.map(_ => @bench.monotonic_clock_start())
        let length = shared.get_int(index, offset=4)
        let payload = Some(shared.get_bytes(index, 8, length)) catch {
          _ => None
        }
        if timing is Some(timing) && read is Some(clock) {
          timing.read_us += @bench.monotonic_clock_end(clock)
          if payload is Some(payload) {
            timing.output_bytes += payload.length().to_int64()
          }
        }
        let replay = timing.map(_ => @bench.monotonic_clock_start())
        let consumed = payload is Some(payload) && consume(payload)
        if timing is Some(timing) && replay is Some(clock) {
          timing.replay_us += @bench.monotonic_clock_end(clock)
        }
        if consumed {
          stats.worker_results += 1
        } else {
          replay_original(index, true)
        }
      }
      _ => replay_original(index, true)
    }
  }
}
