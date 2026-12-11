// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/files.hpp

///|
pub trait TurnDataArchive {
  fn turn_data_storage(Self) -> TurnDataContainerImpl
}

///|
pub impl TurnDataArchive for TurnDataContainerImpl with fn turn_data_storage(
  self,
) {
  self
}

///|
pub impl TurnDataArchive for TurnDataContainer with fn turn_data_storage(self) {
  self.data
}

///|
pub impl TurnDataArchive for TurnDataView with fn turn_data_storage(self) {
  self.data
}

///|
pub fn read_turn_data(path : String) -> (TurnDataContainerImpl, UInt32) raise {
  let turn_data = TurnDataContainerImpl::new()
  let checksum = read_turn_data_into(path, turn_data)
  (turn_data, checksum)
}

///|
pub fn[T : TurnDataArchive] read_turn_data_into(
  path : String,
  turn_data : T,
) -> UInt32 raise {
  let reader = @io.TarFileReader::new(path, @io.VerifyFingerprint)
  let checksum = try {
    let checksum : UInt32 = reader.read_one("/common/connectivity_checksum")
    read(reader, "/common/turn_data", turn_data.turn_data_storage())
    checksum
  } catch {
    error => {
      reader.close() catch {
        _ => ()
      }
      raise error
    }
  }
  reader.close()
  checksum
}

///|
pub fn[T : TurnDataArchive] write_turn_data(
  path : String,
  turn_data : T,
  connectivity_checksum : UInt32,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  try {
    writer.write_element_count64("/common/connectivity_checksum", 1UL)
    writer.write_one("/common/connectivity_checksum", connectivity_checksum)
    write(writer, "/common/turn_data", turn_data.turn_data_storage())
  } catch {
    error => {
      writer.close() catch {
        _ => ()
      }
      raise error
    }
  }
  writer.finish()
}
