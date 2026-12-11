// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/files.hpp

///|
pub fn read_graph(
  path : String,
  metrics : Map[String, ContractedMetric],
) -> UInt32 raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let connectivity_checksum = reader.read_one("/ch/connectivity_checksum")
  for name, metric in metrics {
    read(reader, "/ch/metrics/" + name, metric)
  }
  connectivity_checksum
}

///|
pub fn write_graph(
  path : String,
  metrics : Map[String, ContractedMetric],
  connectivity_checksum : UInt32,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  defer (writer.close() catch { _ => () })
  writer.write_element_count64("/ch/connectivity_checksum", 1UL)
  writer.write_one("/ch/connectivity_checksum", connectivity_checksum)
  for name, metric in metrics {
    write(writer, "/ch/metrics/" + name, metric)
  }
  writer.finish()
}

///|
pub fn read_graph_view(
  path : String,
  metrics : Map[String, ContractedMetricView],
) -> UInt32 raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let connectivity_checksum = reader.read_one("/ch/connectivity_checksum")
  for name, metric in metrics {
    read_view(reader, "/ch/metrics/" + name, metric)
  }
  connectivity_checksum
}

///|
pub fn write_graph_view(
  path : String,
  metrics : Map[String, ContractedMetricView],
  connectivity_checksum : UInt32,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  defer (writer.close() catch { _ => () })
  writer.write_element_count64("/ch/connectivity_checksum", 1UL)
  writer.write_one("/ch/connectivity_checksum", connectivity_checksum)
  for name, metric in metrics {
    write_view(writer, "/ch/metrics/" + name, metric)
  }
  writer.finish()
}
