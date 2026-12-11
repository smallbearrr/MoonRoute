// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/indexed_data.hpp, include/util/packed_vector.hpp, include/util/range_table.hpp

///|
/// Reads named archive entries. Word readers decode little-endian entries and
/// raise when the entry size differs from the requested element count.
pub(all) struct ArchiveReader {
  read_bytes : (String) -> Bytes raise
  read_words32 : (String, Int32) -> Array[UInt32] raise
  read_words64 : (String, Int32) -> Array[UInt64] raise
}

///|
/// Writes named archive entries. Word writers encode values in little-endian order.
pub(all) struct ArchiveWriter {
  write_bytes : (String, Bytes) -> Unit raise
  write_words32 : (String, ArrayView[UInt32]) -> Unit raise
  write_words64 : (String, ArrayView[UInt64]) -> Unit raise
}

///|
fn ArchiveReader::read_element_count(
  self : ArchiveReader,
  name : String,
) -> Int32 raise {
  let words = (self.read_words64)(name + ".meta", 1)
  checked_tar_count(words[0])
}

///|
fn ArchiveWriter::write_element_count(
  self : ArchiveWriter,
  name : String,
  count : Int32,
) -> Unit raise {
  (self.write_words64)(name + ".meta", [count.to_uint64()])
}

///|
fn checked_tar_count(count : UInt64) -> Int32 raise @base.Exception {
  if count > 2147483647UL {
    raise @base.exception("archive element count exceeds array capacity")
  }
  count.to_int()
}

///|
fn ArchiveReader::read_sized_bytes(
  self : ArchiveReader,
  name : String,
  count : Int32,
) -> Array[Byte] raise {
  let bytes = (self.read_bytes)(name)
  if bytes.length() != count {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      name + ": Datatype size does not match file size.",
    )
  }
  bytes.to_array()
}
