// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/files.hpp

///|
pub fn[T : CellMetricSerialization] read_cell_metrics(
  path : String,
  metrics : Map[String, Array[T]],
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  try {
    for metric_name in metrics.keys() {
      let prefix = "/mld/metrics/" + metric_name + "/exclude"
      let count = reader.read_element_count64(prefix)
      guard count <= 2147483647UL else {
        raise @base.exception("cell metric count exceeds array capacity")
      }
      let exclude_metrics = Array::makei(count.to_int(), _ => {
        CellMetricSerialization::empty()
      })
      for index, metric in exclude_metrics {
        read_cell_metric(reader, prefix + "/" + index.to_string(), metric)
      }
      metrics[metric_name] = exclude_metrics
    }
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
pub fn[T : CellMetricSerialization] write_cell_metrics(
  path : String,
  metrics : Map[String, Array[T]],
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    for metric_name in metrics.keys() {
      let exclude_metrics = metrics[metric_name]
      let prefix = "/mld/metrics/" + metric_name + "/exclude"
      writer.write_element_count64(prefix, exclude_metrics.length().to_uint64())
      for index, metric in exclude_metrics {
        write_cell_metric(writer, prefix + "/" + index.to_string(), metric)
      }
    }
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
pub fn read_customizer_graph_file(
  path : String,
  graph : CustomizerMultiLevelGraph,
  connectivity_checksum : @ref.Ref[UInt32],
) -> Unit raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  try {
    let checksum = reader.read_one("/mld/connectivity_checksum")
    read_customizer_graph(reader, "/mld/multilevelgraph", graph)
    graph.graph.connectivity_checksum = checksum
    connectivity_checksum.val = checksum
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
pub fn write_customizer_graph_file(
  path : String,
  graph : CustomizerMultiLevelGraph,
  connectivity_checksum : UInt32,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    writer.write_element_count64("/mld/connectivity_checksum", 1UL)
    writer.write_from("/mld/connectivity_checksum", [connectivity_checksum][:])
    write_customizer_graph(writer, "/mld/multilevelgraph", graph)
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
