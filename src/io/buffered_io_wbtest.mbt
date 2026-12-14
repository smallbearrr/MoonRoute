// MoonRoute infrastructure, no OSRM source.

///|
test "file writer flushes exact and crossed buffer boundaries" {
  let path = "file_writer_buffer_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let size = 1048576
  let writer = FileWriter::new(path, HasNoFingerprint)
  defer (writer.close() catch { _ => () })
  writer.write_bytes(b"")
  writer.flush()
  assert_eq(@sys.stat_path(path), (0L, true))
  writer.write_bytes(Bytes::make(size, b'a')[:])
  writer.flush()
  assert_eq(@sys.stat_path(path), (size.to_int64(), true))
  writer.write_bytes(Bytes::make(size - 1, b'b')[:])
  writer.write_bytes(b"cde")
  writer.write_bytes(b"")
  writer.seek(2L * size.to_int64() - 2L)
  writer.write_bytes(b"xy")
  writer.close()

  let reader = FileReader::new(path, HasNoFingerprint)
  defer reader.close()
  assert_eq(reader.get_size(), 2L * size.to_int64() + 2L)
  assert_eq(reader.read_bytes(size), Bytes::make(size, b'a'))
  assert_eq(reader.read_bytes(size - 2), Bytes::make(size - 2, b'b'))
  assert_eq(reader.read_bytes(4), b"xyde")
}

///|
test "flush retry resumes at the unwritten byte after a short write" {
  let path = "file_writer_flush_retry_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = FileWriter::new(path, HasNoFingerprint)
  defer (writer.close() catch { _ => () })
  writer.write_bytes(b"abcde")
  try {
    writer.flush_pending((bytes, count) => {
      if count == 5L {
        @sys.fileio_write(writer.descriptor, bytes, 2L)
      } else {
        raise @base.exception("write interrupted after two bytes")
      }
    })
    fail("expected write failure")
  } catch {
    @base.RuntimeError::RuntimeError(@base.FileWriteError, _) => ()
    error => raise error
  }
  assert_eq(@sys.stat_path(path), (2L, true))
  assert_eq(writer.position, 5L)
  writer.flush()
  assert_eq(@sys.stat_path(path), (5L, true))
  writer.close()

  let reader = FileReader::new(path, HasNoFingerprint)
  defer reader.close()
  assert_eq(reader.read_bytes(5), b"abcde")
}

///|
test "large file and tar arrays preserve little-endian bytes and values" {
  let file_path = "large_file_array_test.tmp"
  let tar_path = "large_tar_array_test.tmp"
  defer (@sys.fileio_remove(file_path) catch { _ => () })
  defer (@sys.fileio_remove(tar_path) catch { _ => () })
  let count = 262145
  let values = Array::makei(count, i => i.reinterpret_as_uint() * 0x04030201U)
  let writer = FileWriter::new(file_path, HasNoFingerprint)
  writer.write_from(values[:])
  writer.close()
  let reader = FileReader::new(file_path, HasNoFingerprint)
  defer reader.close()
  let bytes = reader.read_bytes(count * 4)
  assert_eq(bytes[:8].to_owned(), b"\x00\x00\x00\x00\x01\x02\x03\x04")
  reader.seek(0L)
  let decoded : Array[UInt32] = reader.read_into(count)
  assert_eq(decoded, values)
  let archive = TarFileWriter::new(tar_path, HasNoFingerprint)
  let mut index = 0
  archive.write_streaming("values", count.to_uint64(), () => {
    let value = values[index]
    index += 1
    value
  })
  archive.close()
  let archive = TarFileReader::new(tar_path, HasNoFingerprint)
  defer archive.close()
  assert_eq(archive.read_entry_bytes("values"), bytes)
  let decoded : Array[UInt32] = archive.read_into("values", count~)
  assert_eq(decoded, values)
}

///|
test "tar generators see the position of each element" {
  let path = "tar_stream_positions_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = TarFileWriter::new(path, HasNoFingerprint)
  writer.write_streaming("offsets", 2UL, () => {
    writer.file.position.reinterpret_as_uint64()
  })
  writer.close()
  let reader = TarFileReader::new(path, HasNoFingerprint)
  defer reader.close()
  let positions : Array[UInt64] = reader.read_into("offsets", count=2)
  assert_eq(positions, [512UL, 520UL])
}

///|
test "tar generator can seek to its current position between values" {
  let path = "tar_stream_seek_current_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = TarFileWriter::new(path, HasNoFingerprint)
  let mut calls = 0
  writer.write_streaming("values", 2UL, () => {
    calls += 1
    if calls == 2 {
      writer.file.seek(writer.file.position)
    }
    if calls == 1 {
      11UL
    } else {
      22UL
    }
  })
  writer.close()
  let reader = TarFileReader::new(path, HasNoFingerprint)
  defer reader.close()
  let values : Array[UInt64] = reader.read_into("values", count=2)
  assert_eq(values, [11UL, 22UL])
}

///|
test "file writer seeks backward and resumes at the flushed end" {
  let path = "file_writer_seek_resume_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = FileWriter::new(path, HasNoFingerprint)
  writer.write_bytes(b"abcdef")
  writer.seek(2L)
  writer.write_bytes(b"XY")
  writer.seek(6L)
  writer.write_bytes(b"gh")
  writer.close()
  let reader = FileReader::new(path, HasNoFingerprint)
  defer reader.close()
  assert_eq(reader.read_bytes(8), b"abXYefgh")
}

///|
test "tar generator can overwrite earlier bytes and resume at the end" {
  let path = "tar_stream_seek_resume_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = TarFileWriter::new(path, HasNoFingerprint)
  let mut calls = 0
  writer.write_streaming("values", 3UL, () => {
    calls += 1
    if calls == 3 {
      let end = writer.file.position
      writer.file.seek(end - 16L)
      writer.file.write_one(44UL)
      writer.file.seek(end)
    }
    calls.to_uint64() * 11UL
  })
  writer.close()
  let reader = TarFileReader::new(path, HasNoFingerprint)
  defer reader.close()
  let values : Array[UInt64] = reader.read_into("values", count=3)
  assert_eq(values, [44UL, 22UL, 33UL])
}

///|
test "a failed tar generator preserves the bytes it already produced" {
  let path = "tar_stream_partial_entry_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = TarFileWriter::new(path, HasNoFingerprint)
  let mut calls = 0
  try {
    writer.write_streaming("values", 3UL, () => {
      calls += 1
      if calls == 2 {
        raise @base.exception("generator failed")
      }
      0x01020304U
    })
    fail("expected generator error")
  } catch {
    @base.Exception::Exception("generator failed") => ()
    error => raise error
  }
  assert_eq(calls, 2)
  assert_eq(writer.file.position, 516L)
  try {
    writer.close()
    fail("expected incomplete archive error")
  } catch {
    @base.RuntimeError::RuntimeError(@base.FileIOError, _) => ()
    error => raise error
  }
  let file = FileReader::new(path, HasNoFingerprint)
  defer file.close()
  assert_eq(file.get_size(), 516L)
  file.seek(512L)
  assert_eq(file.read_bytes(4), b"\x04\x03\x02\x01")
}

///|
test "stream callback errors preserve the unread values and position" {
  let path = "file_stream_resume_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let writer = FileWriter::new(path, HasNoFingerprint)
  writer.write_from([10U, 20U, 30U])
  writer.close()
  let reader = FileReader::new(path, HasNoFingerprint)
  defer reader.close()
  try {
    reader.read_streaming(3UL, (value : UInt32) => {
      assert_eq(value, 10U)
      assert_eq(reader.position, 4L)
      raise @base.exception("stop")
    })
    fail("expected callback error")
  } catch {
    @base.Exception::Exception("stop") => ()
    error => raise error
  }
  assert_eq(reader.read_one(), 20U)
  assert_eq(reader.read_bytes(4), b"\x1e\x00\x00\x00")
}

///|
test "fixed-width composite and float values retain their bytes" {
  let path = "fixed_width_file_io_test.tmp"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let fingerprint = FingerPrint::get_valid()
  let writer = FileWriter::new(path, HasNoFingerprint)
  writer.write_from([fingerprint, fingerprint])
  writer.write_from([1.25F, -0.0F])
  writer.write_from([-0.125, -0.0])
  writer.close()
  let reader = FileReader::new(path, HasNoFingerprint)
  defer reader.close()
  let fingerprints : Array[FingerPrint] = reader.read_into(2)
  for value in fingerprints {
    assert_eq(value.to_bytes(), fingerprint.to_bytes())
  }
  assert_eq(reader.read_bytes(8), b"\x00\x00\xa0\x3f\x00\x00\x00\x80")
  assert_eq(
    reader.read_bytes(16),
    b"\x00\x00\x00\x00\x00\x00\xc0\xbf\x00\x00\x00\x00\x00\x00\x00\x80",
  )
}
