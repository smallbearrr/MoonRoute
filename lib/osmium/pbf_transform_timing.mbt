// MoonRoute infrastructure, no OSRM source.

///|
const PBF_WORKER_TIMING_STRIDE : Int32 = 64

///|
priv struct PbfWorkerTiming {
  mut decode_us : Double
  mut transform_us : Double
  mut write_us : Double
  mut input_bytes : Int64
  mut output_bytes : Int64
  mut entities : Int64
  mut failed_decodes : Int32
}

///|
fn PbfWorkerTiming::new() -> Self {
  {
    decode_us: 0.0,
    transform_us: 0.0,
    write_us: 0.0,
    input_bytes: 0L,
    output_bytes: 0L,
    entities: 0L,
    failed_decodes: 0,
  }
}

///|
fn PbfWorkerTiming::publish(
  self : Self,
  output : @sys.ForkJoinBuffer,
  start : Int32,
  end : Int32,
) -> Unit raise {
  output.set_int(start, end, offset=4)
  output.set_double(start, self.decode_us, offset=8)
  output.set_double(start, self.transform_us, offset=16)
  output.set_double(start, self.write_us, offset=24)
  output.set_int64(start, self.input_bytes, offset=32)
  output.set_int64(start, self.output_bytes, offset=40)
  output.set_int64(start, self.entities, offset=48)
  output.set_int(start, self.failed_decodes, offset=56)
  output.set_int(start, @sys.shm_process_id())
}

///|
fn pbf_timing_line(line : String) -> Unit {
  let bytes = @utf8.encode(line + "\n")
  ignore(@sys.fileio_write(2, bytes, bytes.length().to_int64())) catch {
    _ => ()
  }
}

///|
fn report_pbf_workers(
  batch : Int32,
  length : Int32,
  output : @sys.ForkJoinBuffer,
) -> Unit raise {
  for start in 0..<length {
    let pid = output.get_int(start)
    if pid > 0 {
      let end = output.get_int(start, offset=4)
      let decode = output.get_double(start, offset=8)
      let transform = output.get_double(start, offset=16)
      let write = output.get_double(start, offset=24)
      let input = output.get_int64(start, offset=32)
      let bytes = output.get_int64(start, offset=40)
      let entities = output.get_int64(start, offset=48)
      let bad = output.get_int(start, offset=56)
      pbf_timing_line(
        "PBF worker timing batch=\{batch} range=\{start}..\{end} pid=\{pid} decode_us=\{decode} profile_encode_us=\{transform} slot_write_us=\{write} input_bytes=\{input} output_bytes=\{bytes} entities=\{entities} decode_failures=\{bad}",
      )
    }
  }
}

///|
priv struct PbfBatchTiming {
  mut allocate_us : Double
  mut start_us : Double
  mut wait_us : Double
  mut read_us : Double
  mut replay_us : Double
  mut fallback_us : Double
  mut output_bytes : Int64
}

///|
fn PbfBatchTiming::new() -> Self {
  {
    allocate_us: 0.0,
    start_us: 0.0,
    wait_us: 0.0,
    read_us: 0.0,
    replay_us: 0.0,
    fallback_us: 0.0,
    output_bytes: 0L,
  }
}
