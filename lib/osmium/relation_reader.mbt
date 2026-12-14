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
