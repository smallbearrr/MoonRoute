// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/exception.hpp
// Copyright (c) 2017, Project OSRM contributors
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
// Redistributions of source code must retain the above copyright notice, this list
// of conditions and the following disclaimer.
// Redistributions in binary form must reproduce the above copyright notice, this
// list of conditions and the following disclaimer in the documentation and/or
// other materials provided with the distribution.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
// ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
// ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
pub(all) suberror Exception {
  Exception(String)
}

///|
pub fn exception(message : String) -> Exception {
  Exception::Exception(message)
}

///|
pub fn what(error : Exception) -> String {
  match error {
    Exception::Exception(message) => message
  }
}

///|
pub(all) suberror DisabledDatasetException {
  DisabledDatasetException(String)
}

///|
pub fn DisabledDatasetException::new(
  dataset : String,
) -> DisabledDatasetException {
  DisabledDatasetException::DisabledDatasetException(dataset)
}

///|
pub fn DisabledDatasetException::dataset(
  self : DisabledDatasetException,
) -> String {
  match self {
    DisabledDatasetException::DisabledDatasetException(dataset) => dataset
  }
}

///|
pub fn DisabledDatasetException::what(
  self : DisabledDatasetException,
) -> String {
  let dataset = self.dataset()
  "DisabledDatasetException: Your query tried to access the disabled dataset \{dataset}. Please check your configuration: https://github.com/Project-OSRM/osrm-backend/wiki/Disabled-Datasets"
}

///|
pub let error_descriptions : ReadOnlyArray[String] = [
  "", "", "Fingerprint did not match the expected value", "File is incompatible with this version of OSRM",
  "Problem opening file", "Problem reading from file", "Problem writing to file",
  "I/O error occurred", "Unexpected end of file", "The dataset you are trying to load is not compatible with the routing algorithm you want to use.",
  "Incompatible algorithm", "Unknown feature dataset",
]

///|
pub fn runtime_error(
  message : String,
  code : ErrorCode,
  sourceref : String,
  possiblecause : String?,
) -> RuntimeError {
  let explanation = error_descriptions[code.value()]
  let cause = match possiblecause {
    Some(text) => " (possible cause: \"\{text}\")"
    None => ""
  }
  RuntimeError::RuntimeError(
    code,
    "\{explanation}: \{message}\{cause} (at \{sourceref})",
  )
}

///|
pub fn RuntimeError::get_code(self : RuntimeError) -> ErrorCode {
  match self {
    RuntimeError::RuntimeError(code, _) => code
  }
}
