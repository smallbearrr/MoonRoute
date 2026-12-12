// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/store.cpp
// Original copyright notice retained below.

///|
// A region record contains a 255-byte name, an 8-byte timestamp and a
// 2-byte project ID. The timestamp and the record stride are 8-byte aligned.
const STORAGE_REGION_STRIDE = 272

///|
const STORAGE_REGION_KEY_OFFSET : Int32 = @io.MAX_SHARED_REGIONS *
  STORAGE_REGION_STRIDE

///|
pub impl SharedMonitorData for @io.SharedRegionRegister with fn name() {
  @io.SharedRegionRegister::name()
}

///|
pub impl SharedMonitorData for @io.SharedRegionRegister with fn size() {
  STORAGE_REGION_KEY_OFFSET + @io.MAX_SHM_KEYS
}

///|
pub impl SharedMonitorData for @io.SharedRegionRegister with fn alignment() {
  8
}

///|
pub impl SharedMonitorData for @io.SharedRegionRegister with fn from_bytes(
  bytes,
) {
  let result = @io.SharedRegionRegister::new()
  for slot in 0..<@io.MAX_SHARED_REGIONS {
    let offset = slot * STORAGE_REGION_STRIDE
    let region = result.get_region(slot.to_uint16())
    for i in 0..<region.name.length() {
      region.name[i] = bytes[offset + i]
    }
    region.timestamp = bytes.unsafe_read_uint64_le(offset + 256)
    region.proj_id = @io.Bytewise::from_bytes(bytes[offset + 264:offset + 266]) catch {
      _ => 0
    }
  }
  for i in 0..<@io.MAX_SHM_KEYS {
    result.shm_key_in_use[i] = bytes[STORAGE_REGION_KEY_OFFSET + i] != 0
  }
  result
}

///|
pub impl SharedMonitorData for @io.SharedRegionRegister with fn to_bytes(self) {
  let bytes = FixedArray::make(
    STORAGE_REGION_KEY_OFFSET + @io.MAX_SHM_KEYS,
    b'\x00',
  )
  for slot in 0..<@io.MAX_SHARED_REGIONS {
    let offset = slot * STORAGE_REGION_STRIDE
    let region = self.get_region(slot.to_uint16())
    for i, byte in region.name {
      bytes[offset + i] = byte
    }
    bytes.unsafe_write_uint64_le(offset + 256, region.timestamp)
    let project = @io.Bytewise::to_bytes(region.proj_id)
    bytes[offset + 264] = project[0]
    bytes[offset + 265] = project[1]
  }
  for i, reserved in self.shm_key_in_use {
    if reserved {
      bytes[STORAGE_REGION_KEY_OFFSET + i] = b'\x01'
    }
  }
  Bytes::from_array(bytes[:])
}

///|
/// Returns the shared memory names removed when clearing the registry locks.
pub fn shared_region_register_shm_names() -> Array[String] {
  [segment_name(@io.SharedRegionRegister::name())]
}
