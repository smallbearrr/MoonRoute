// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/fingerprint.hpp, src/util/fingerprint.cpp

///|
#derive(Eq)
pub(all) enum OperatingSystem {
  Unknown
  Linux
  Windows
  MacOS
  FreeBSD
  Other
}

///|
#derive(Eq)
pub(all) enum Endianness {
  Unknown
  Little
  Big
}

///|
pub struct FingerPrint {
  priv bytes : Bytes
}

///|
const MAJOR_OFFSET : Int32 = 4

///|
const MINOR_OFFSET : Int32 = 5

///|
const PATCH_OFFSET : Int32 = 6

///|
const OS_OFFSET : Int32 = 7

///|
const ENDIANNESS_OFFSET : Int32 = 8

///|
const POINTER_BYTES_OFFSET : Int32 = 9

///|
const CHECKSUM_OFFSET : Int32 = 10

///|
let fingerprint_magic : Bytes = b"OSRP"

///|
// OS zero and pointer width zero identify the fixed-width little-endian format.
let portable_dataset_descriptor : Bytes = b"\x00\x01\x00"

///|
// CRC-8-CCITT over the bytes preceding the checksum.
fn fingerprint_checksum(bytes : BytesView) -> Byte {
  let mut checksum = 0
  for byte in bytes {
    checksum = checksum ^ byte.to_int()
    for _ in 0..<8 {
      if (checksum & 0x80) != 0 {
        checksum = ((checksum << 1) ^ 0x07) & 0xFF
      } else {
        checksum = (checksum << 1) & 0xFF
      }
    }
  }
  checksum.to_byte()
}

///|
/// Reads the fixed-width representation. Use `is_valid` to check its contents.
pub fn FingerPrint::from_bytes(bytes : Bytes) -> FingerPrint? {
  if bytes.length() == CHECKSUM_OFFSET + 1 {
    Some({ bytes, })
  } else {
    None
  }
}

///|
/// Returns the 11-byte representation used in dataset files.
pub fn FingerPrint::to_bytes(self : FingerPrint) -> Bytes {
  self.bytes
}

///|
#cfg(target="native")
fn uses_portable_fingerprint() -> Bool {
  false
}

///|
#cfg(not(target="native"))
fn uses_portable_fingerprint() -> Bool {
  true
}

///|
pub fn FingerPrint::get_valid() -> FingerPrint {
  let bytes : Array[Byte] = [
    fingerprint_magic[0],
    fingerprint_magic[1],
    fingerprint_magic[2],
    fingerprint_magic[3],
    @base.VERSION_MAJOR.to_byte(),
    @base.VERSION_MINOR.to_byte(),
    @base.VERSION_PATCH.to_byte(),
  ]
  if uses_portable_fingerprint() {
    for byte in portable_dataset_descriptor {
      bytes.push(byte)
    }
  } else {
    let endianness : Byte = match @sys.is_little_endian() {
      Some(true) => 1
      Some(false) => 2
      None => 0
    }
    bytes.push(@sys.operating_system().to_byte())
    bytes.push(endianness)
    bytes.push(@sys.pointer_bytes().to_byte())
  }
  let checksum = fingerprint_checksum(Bytes::from_array(bytes[:])[:])
  bytes.push(checksum)
  { bytes: Bytes::from_array(bytes[:]), }
}

///|
pub fn FingerPrint::is_valid(self : FingerPrint) -> Bool {
  self.bytes[:MAJOR_OFFSET] == fingerprint_magic[:] &&
  self.bytes[CHECKSUM_OFFSET] ==
  fingerprint_checksum(self.bytes[:CHECKSUM_OFFSET])
}

///|
fn FingerPrint::is_portable_dataset(self : FingerPrint) -> Bool {
  self.bytes[OS_OFFSET:CHECKSUM_OFFSET] == portable_dataset_descriptor[:]
}

///|
fn FingerPrint::has_supported_native_layout(self : FingerPrint) -> Bool {
  self.bytes[ENDIANNESS_OFFSET] == 1 &&
  (match (self.bytes[OS_OFFSET], self.bytes[POINTER_BYTES_OFFSET]) {
    (1, 8) | (2, 8) | (3, 8) => true
    _ => false
  })
}

///|
pub fn FingerPrint::is_abi_compatible(
  self : FingerPrint,
  other : FingerPrint,
) -> Bool {
  if self.bytes[OS_OFFSET:CHECKSUM_OFFSET] ==
    other.bytes[OS_OFFSET:CHECKSUM_OFFSET] {
    true
  } else if uses_portable_fingerprint() && self.is_portable_dataset() {
    other.has_supported_native_layout() ||
    // Preserve reads of files written with the previous portable descriptor.
    other.bytes[OS_OFFSET:CHECKSUM_OFFSET] == b"\x00\x01\x04"[:]
  } else {
    // A native reader can decode the marked format. Native datasets still
    // require an exact ABI match.
    self.has_supported_native_layout() && other.is_portable_dataset()
  }
}

///|
pub fn FingerPrint::is_data_compatible(
  self : FingerPrint,
  other : FingerPrint,
) -> Bool {
  self.is_valid() &&
  other.get_major_version() == self.get_major_version() &&
  other.get_minor_version() == self.get_minor_version() &&
  self.is_abi_compatible(other)
}

///|
pub fn FingerPrint::get_major_version(self : FingerPrint) -> Int32 {
  self.bytes[MAJOR_OFFSET].to_int()
}

///|
pub fn FingerPrint::get_minor_version(self : FingerPrint) -> Int32 {
  self.bytes[MINOR_OFFSET].to_int()
}

///|
pub fn FingerPrint::get_patch_version(self : FingerPrint) -> Int32 {
  self.bytes[PATCH_OFFSET].to_int()
}

///|
pub fn FingerPrint::get_operating_system(self : FingerPrint) -> OperatingSystem {
  match self.bytes[OS_OFFSET] {
    1 => Linux
    2 => Windows
    3 => MacOS
    4 => FreeBSD
    255 => Other
    _ => Unknown
  }
}

///|
pub fn FingerPrint::get_operating_system_string(self : FingerPrint) -> String {
  match self.get_operating_system() {
    Linux => "Linux"
    Windows => "Windows"
    MacOS => "macOS"
    FreeBSD => "FreeBSD"
    Other => "other"
    Unknown => "unknown"
  }
}

///|
pub fn FingerPrint::get_endianness_string(self : FingerPrint) -> String {
  let endianness : Endianness = match self.bytes[ENDIANNESS_OFFSET] {
    1 => Little
    2 => Big
    _ => Unknown
  }
  match endianness {
    Little => "little-endian"
    Big => "big-endian"
    Unknown => "unknown-endian"
  }
}

///|
pub fn FingerPrint::get_pointer_bytes(self : FingerPrint) -> Int32 {
  self.bytes[POINTER_BYTES_OFFSET].to_int()
}
