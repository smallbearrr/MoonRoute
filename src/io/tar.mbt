// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/tar.hpp

///|
#derive(Eq, Debug)
pub(all) struct FileEntry {
  name : String
  size : Int64
  offset : Int64
}

///|
pub struct TarFileReader {
  file : FileReader
  index : @tar.TarIndex
}

///|
pub fn TarFileReader::new(
  path : String,
  flag : FingerprintFlag,
) -> TarFileReader raise {
  let file = FileReader::new(path, HasNoFingerprint)
  try {
    let index = @tar.read_index(file.get_size(), (offset, count) => {
      file.seek(offset)
      file.read_bytes(count)
    }) catch {
      @tar.TarError::_ as error =>
        raise io_error(@base.FileIOError, path, error)
      error => raise error
    }
    let reader : TarFileReader = { file, index, }
    if flag == VerifyFingerprint {
      verify_fingerprint(path, reader.read_entry_bytes("osrm_fingerprint.meta"))
    }
    reader
  } catch {
    error => {
      file.close() catch {
        _ => ()
      }
      raise error
    }
  }
}

///|
pub fn TarFileReader::close(self : TarFileReader) -> Unit raise {
  self.file.close()
}

///|
pub fn TarFileReader::list(self : TarFileReader) -> Array[FileEntry] {
  self.index
  .entries()
  .map(entry => {
    name: entry.name,
    size: entry.size,
    offset: entry.data_offset,
  })
}

///|
fn TarFileReader::find(
  self : TarFileReader,
  name : String,
) -> @tar.TarEntry raise {
  match self.index.find(name) {
    Some(value) => value
    None =>
      raise @base.RuntimeError::RuntimeError(
        @base.FileIOError,
        self.file.path + " : " + name + " : entry not found",
      )
  }
}

///|
pub fn TarFileReader::read_entry_bytes(
  self : TarFileReader,
  name : String,
) -> Bytes raise {
  let entry = self.find(name)
  if entry.size > 2147483647L {
    raise @base.exception("entry exceeds byte array capacity, use streaming")
  }
  self.file.seek(entry.data_offset)
  self.file.read_bytes(entry.size.to_int()) catch {
    error =>
      raise io_error(@base.FileReadError, self.file.path + " : " + name, error)
  }
}

///|
pub fn[T : Bytewise] TarFileReader::read_into(
  self : TarFileReader,
  name : String,
  count~ : Int32 = 1,
) -> Array[T] raise {
  let entry = self.find(name)
  let width = T::byte_width()
  if count < 0 ||
    width <= 0 ||
    entry.size != count.to_int64() * width.to_int64() {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      name + ": Datatype size does not match file size.",
    )
  }
  self.file.seek(entry.data_offset)
  self.file.read_into(count) catch {
    error =>
      raise io_error(@base.FileReadError, self.file.path + " : " + name, error)
  }
}

///|
pub fn[T : Bytewise] TarFileReader::read_streaming(
  self : TarFileReader,
  name : String,
  out : (T) -> Unit raise,
) -> Unit raise {
  let entry = self.find(name)
  let width = T::byte_width()
  if width <= 0 || entry.size % width.to_int64() != 0L {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      name + ": Datatype size does not match file size.",
    )
  }
  self.file.seek(entry.data_offset)
  self.file.read_values(
    (entry.size / width.to_int64()).reinterpret_as_uint64(),
    out,
    entry=Some(name),
  )
}

///|
pub fn[T : Bytewise] TarFileReader::read_one(
  self : TarFileReader,
  name : String,
) -> T raise {
  let values : Array[T] = self.read_into(name)
  values[0]
}

///|
pub fn TarFileReader::read_element_count64(
  self : TarFileReader,
  name : String,
) -> UInt64 raise {
  let values : Array[UInt64] = self.read_into(name + ".meta")
  values[0]
}

///|
pub struct TarFileWriter {
  file : FileWriter
  writer : @tar.TarWriter
  mut finished : Bool
  mut failed : Bool
}

///|
pub fn TarFileWriter::new(
  path : String,
  flag : FingerprintFlag,
) -> TarFileWriter raise {
  let file = FileWriter::new(path, HasNoFingerprint)
  let writer = @tar.TarWriter::new(bytes => {
    file.write_bytes(bytes) catch {
      error => raise io_error(@base.FileIOError, path, error)
    }
  })
  let result : TarFileWriter = { file, writer, finished: false, failed: false, }
  try {
    if flag == GenerateFingerprint {
      result.write_bytes_entry(
        "osrm_fingerprint.meta",
        FingerPrint::get_valid().to_bytes(),
      )
    }
  } catch {
    error => {
      file.close() catch {
        _ => ()
      }
      raise error
    }
  }
  result
}

///|
pub fn TarFileWriter::write_bytes_entry(
  self : TarFileWriter,
  name : String,
  bytes : Bytes,
) -> Unit raise {
  self.ensure_writable()
  try {
    self.writer.begin_entry(name, bytes.length().to_int64())
    self.writer.write(bytes[:])
    self.writer.end_entry()
  } catch {
    error => {
      self.failed = true
      raise io_error(@base.FileIOError, self.file.path + " : " + name, error)
    }
  }
}

///|
pub fn[T : Bytewise] TarFileWriter::write_from(
  self : TarFileWriter,
  name : String,
  values : ArrayView[T],
) -> Unit raise {
  let mut index = 0
  self.write_streaming(name, values.length().to_uint64(), () => {
    let value = values[index]
    index = index + 1
    value
  })
}

///|
pub fn[T : Bytewise] TarFileWriter::write_one(
  self : TarFileWriter,
  name : String,
  value : T,
) -> Unit raise {
  self.write_bytes_entry(name, value.to_bytes())
}

///|
pub fn[T : Bytewise] TarFileWriter::write_streaming(
  self : TarFileWriter,
  name : String,
  count : UInt64,
  next : () -> T raise,
) -> Unit raise {
  let width = T::byte_width()
  self.write_streaming_encoded(name, count, width, encoded => {
    next().encode(encoded, Some(width))
  })
}

///|
fn TarFileWriter::write_streaming_encoded(
  self : TarFileWriter,
  name : String,
  count : UInt64,
  width : Int32,
  encode : (@buffer.Buffer) -> Unit raise,
) -> Unit raise {
  self.ensure_writable()
  let size = checked_offset(0L, count, width)
  try {
    self.writer.begin_entry(name, size)
    let encoded = @buffer.Buffer(
      capacity=size.min(FILE_WRITE_BUFFER_SIZE.to_int64()).to_int(),
    )
    self.file.drain_staged = Some(() => self.write_encoded_block(encoded))
    defer {
      self.file.drain_staged = None
    }
    let mut remaining = count
    while remaining > 0UL {
      // Fit complete elements in the file buffer so a failed flush retains
      // every byte already produced for this block.
      if FILE_WRITE_BUFFER_SIZE - self.file.buffered < width {
        self.file.flush()
      }
      let available = FILE_WRITE_BUFFER_SIZE - self.file.buffered
      let elements = remaining
        .min((available / width).max(1).to_uint64())
        .to_int()
      {
        errdefer (self.file.drain_staged_bytes() catch { _ => () })
        for _ in 0..<elements {
          encode(encoded)
          // The generator sees the logical position after each accepted element.
          self.file.position += width.to_int64()
        }
      }
      self.file.drain_staged_bytes()
      remaining -= elements.to_uint64()
    }
    self.writer.end_entry()
  } catch {
    error => {
      self.failed = true
      match error {
        @tar.TarError::_ =>
          raise io_error(
            @base.FileIOError,
            self.file.path + " : " + name,
            error,
          )
        _ => raise error
      }
    }
  }
}

///|
fn TarFileWriter::write_encoded_block(
  self : TarFileWriter,
  encoded : @buffer.Buffer,
) -> Unit raise {
  if !encoded.is_empty() {
    let bytes = encoded.to_bytes()
    // The sink advances the position as it accepts the staged bytes.
    self.file.position -= bytes.length().to_int64()
    self.writer.write(bytes[:])
    encoded.reset()
  }
}

///|
fn TarFileWriter::ensure_writable(self : TarFileWriter) -> Unit raise {
  if self.failed || self.finished {
    raise @base.RuntimeError::RuntimeError(
      @base.FileIOError,
      self.file.path + " : archive writer is closed or failed",
    )
  }
}

///|
pub fn TarFileWriter::write_element_count64(
  self : TarFileWriter,
  name : String,
  count : UInt64,
) -> Unit raise {
  self.write_one(name + ".meta", count)
}

///|
pub fn TarFileWriter::finish(self : TarFileWriter) -> Unit raise {
  if self.finished {
    self.file.close()
    return
  }
  try {
    self.ensure_writable()
    self.writer.finish()
  } catch {
    error => {
      self.failed = true
      self.file.close() catch {
        _ => ()
      }
      raise io_error(@base.FileIOError, self.file.path, error)
    }
  }
  self.finished = true
  self.file.close()
}

///|
pub fn TarFileWriter::close(self : TarFileWriter) -> Unit raise {
  self.finish()
}
