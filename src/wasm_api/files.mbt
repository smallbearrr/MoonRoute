// MoonRoute infrastructure, no OSRM source.

///|
priv struct Upload {
  bytes : FixedArray[Byte]
  mut written : Int32
}

///|
let uploads : Map[String, Upload] = Map([])

///|
let file_names : Map[String, String] = Map([])

///|
// The reader resolves the leaf index from the virtual root, and the virtual
// file table uses exact keys. Use the same absolute form for all dataset files.
fn vfs_path(path : String) -> String {
  if path.has_prefix("/") {
    path
  } else {
    "/" + path
  }
}

///|
pub fn file_begin(path : String, total_len : Int32) -> String {
  if path.is_empty() || path.contains_code_unit(0) || total_len < 0 {
    return failure("Expected a file name and a non-negative byte length.")
  }
  let key = vfs_path(path)
  if uploads.contains(key) {
    return failure("A write is already in progress for this file.")
  }
  uploads[key] = { bytes: FixedArray::make(total_len, b'\x00'), written: 0, }
  success()
}

///|
pub fn file_append(path : String, chunk : String) -> String {
  guard uploads.get(vfs_path(path)) is Some(upload) else {
    return failure("Begin the file before appending bytes.")
  }
  guard chunk.length() <= upload.bytes.length() - upload.written else {
    return failure("The chunk exceeds the declared file length.")
  }
  // Each UTF-16 code unit carries one byte. A rejected chunk leaves the
  // committed offset untouched so the same span can be written again.
  for index in 0..<chunk.length() {
    let code = chunk[index].to_int()
    if code > 255 {
      return failure("Each chunk code unit must be between 0 and 255.")
    }
    upload.bytes[upload.written + index] = code.to_byte()
  }
  upload.written += chunk.length()
  success()
}

///|
pub fn file_end(path : String) -> String {
  let key = vfs_path(path)
  guard uploads.get(key) is Some(upload) else {
    return failure("Begin the file before completing it.")
  }
  guard upload.written == upload.bytes.length() else {
    return failure("The file has fewer bytes than declared.")
  }
  @sys.vfs_put(key, Bytes::from_array(upload.bytes[:]))
  uploads.remove(key)
  file_names[key] = path
  uploaded_preview.val = None
  success()
}

///|
pub fn file_abort(path : String) -> String {
  uploads.remove(vfs_path(path))
  success()
}

///|
pub fn file_list() -> String {
  let names = @sys.vfs_list().map(path => file_names.get(path).unwrap_or(path))
  names.sort()
  Json::array(names.map(Json::string)).stringify()
}

///|
pub fn file_clear() -> String {
  uploads.clear()
  file_names.clear()
  @sys.vfs_clear()
  uploaded_preview.val = None
  success()
}
