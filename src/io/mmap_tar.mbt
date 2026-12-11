// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/mmap_tar.hpp

///|
/// Owns the read-only mapping used by a tar data map.
pub struct MappedTarFile {
  mut view : @base.VectorView[Byte]?
}

///|
pub fn MappedTarFile::new() -> MappedTarFile {
  { view: None, }
}

///|
pub fn MappedTarFile::close(self : MappedTarFile) -> Unit {
  self.view = None
}

///|
/// A read-only byte range within the mapped tar file.
pub struct DataRange {
  region : MappedTarFile
  offset : Int32
  size : Int32
}

///|
pub type DataMap = Map[String, DataRange]

///|
pub fn DataRange::bytes(self : DataRange) -> ArrayView[Byte] raise {
  match self.region.view {
    Some(view) => view.data()[self.offset:self.offset + self.size]
    None => raise @base.exception("mapped tar file is closed")
  }
}

///|
pub fn mmap_tar_file(path : String, region : MappedTarFile) -> DataMap raise {
  match region.view {
    Some(_) => raise @base.exception("mapped tar file is already open")
    None => ()
  }
  let reader = TarFileReader::new(path, VerifyFingerprint)
  defer (reader.close() catch { _ => () })
  let entries = reader.list()
  region.view = Some(@platform.mmap_file(path))
  let map : DataMap = {}
  for entry in entries {
    map[entry.name] = {
      region,
      offset: entry.offset.to_int(),
      size: entry.size.to_int(),
    }
  }
  map
}
