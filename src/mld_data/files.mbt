// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/files.hpp

///|
pub fn[T : PartitionerSerialization] read_partition(
  path : String,
  partition : T,
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  try {
    read(reader, "/mld/multilevelpartition", partition)
    reader.close()
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
}

///|
pub fn[T : PartitionerSerialization] write_partition(
  path : String,
  partition : T,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    write(writer, "/mld/multilevelpartition", partition)
    writer.finish()
    writer.close()
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
}

///|
pub fn[T : PartitionerSerialization] read_cells(
  path : String,
  storage : T,
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  try {
    read(reader, "/mld/cellstorage", storage)
    reader.close()
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
}

///|
pub fn[T : PartitionerSerialization] write_cells(
  path : String,
  storage : T,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    write(writer, "/mld/cellstorage", storage)
    writer.finish()
    writer.close()
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
}

///|
pub fn read_graph(
  path : String,
  graph : MultiLevelEdgeBasedGraph,
  connectivity_checksum : @ref.Ref[UInt32],
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  try {
    let checksum_count = reader.read_element_count64(
      "/mld/connectivity_checksum",
    )
    guard checksum_count == 1UL else {
      raise @base.RuntimeError::RuntimeError(
        @base.UnexpectedEndOfFile,
        "/mld/connectivity_checksum: Datatype size does not match file size.",
      )
    }
    let checksum : Array[UInt32] = reader.read_into(
      "/mld/connectivity_checksum",
      count=1,
    )
    read(reader, "/mld/multilevelgraph", graph)
    graph.connectivity_checksum = checksum[0]
    connectivity_checksum.val = checksum[0]
    reader.close()
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
}

///|
pub fn write_graph(
  path : String,
  graph : MultiLevelEdgeBasedGraph,
  connectivity_checksum : UInt32,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    writer.write_element_count64("/mld/connectivity_checksum", 1UL)
    writer.write_from("/mld/connectivity_checksum", [connectivity_checksum])
    write(writer, "/mld/multilevelgraph", graph)
    writer.finish()
    writer.close()
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
}
