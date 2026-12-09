// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/error_codes.hpp

///|
pub(all) enum ErrorCode {
  InvalidFingerprint
  IncompatibleFileVersion
  FileOpenError
  FileReadError
  FileWriteError
  FileIOError
  UnexpectedEndOfFile
  IncompatibleDataset
  UnknownAlgorithm
  UnknownFeatureDataset
}

///|
pub fn ErrorCode::value(self : ErrorCode) -> Int32 {
  match self {
    InvalidFingerprint => 2
    IncompatibleFileVersion => 3
    FileOpenError => 4
    FileReadError => 5
    FileWriteError => 6
    FileIOError => 7
    UnexpectedEndOfFile => 8
    IncompatibleDataset => 9
    UnknownAlgorithm => 10
    UnknownFeatureDataset => 11
  }
}

///|
pub(all) suberror RuntimeError {
  RuntimeError(ErrorCode, String)
}
