// MoonRoute infrastructure, no OSRM source.

///|
// Lua prepends the canonical entry directory's ?.lua pattern to package.path
// before opening the entry at its original path. For a symlinked entry, the
// first module candidates are beside the target. These are all the requires
// in the locked script graph.
let standard_car_sources : ReadOnlyArray[(String, Int32, FixedArray[UInt32])] = [
  (
    "car.lua",
    19483,
    [
      0x57778a75U, 0x7711e2ebU, 0xef95d304U, 0xe03e6ddfU, 0x1a569311U, 0x0d13a151U,
      0x91464234U, 0x4d59fa66U,
    ],
  ),
  (
    "lib/set.lua",
    445,
    [
      0xb15c7312U, 0x7b0e1866U, 0xccde4c6aU, 0x7790793bU, 0x0b48fc8aU, 0x9aa692cfU,
      0x924514f5U, 0x0caf4bc3U,
    ],
  ),
  (
    "lib/sequence.lua",
    253,
    [
      0xac44c891U, 0xd08f3723U, 0x39033d76U, 0xd18e2b4aU, 0x007108d0U, 0x46eb1b8fU,
      0x99d591ffU, 0xbc8a8e24U,
    ],
  ),
  (
    "lib/way_handlers.lua",
    30047,
    [
      0x4d503da9U, 0xa7d1fb22U, 0x28f869e2U, 0x18404524U, 0xcf9cca70U, 0x27c382e0U,
      0x6ae65830U, 0xf007a6c0U,
    ],
  ),
  (
    "lib/relations.lua",
    6783,
    [
      0x9a099167U, 0xd9d988f8U, 0x873e0852U, 0xf7ff1011U, 0x70f06ca6U, 0xe43acc5fU,
      0x0d4fb117U, 0xca5b2a24U,
    ],
  ),
  (
    "lib/obstacles.lua",
    2054,
    [
      0x2b6ba148U, 0x9e1ea868U, 0x38a7fb4aU, 0xe69e7937U, 0x08dce602U, 0x843ba7f2U,
      0x55abd9a0U, 0xb50b3238U,
    ],
  ),
  (
    "lib/access.lua",
    1050,
    [
      0xca4d1e49U, 0xdf9edbcaU, 0xb19a1fbdU, 0xa9d49f9cU, 0xaae13184U, 0x69fa4613U,
      0x0765f190U, 0x76f7a4d0U,
    ],
  ),
  (
    "lib/maxspeed.lua",
    459,
    [
      0x1a0503cbU, 0xd4c748d4U, 0x7eef5c60U, 0x6cc13d21U, 0x6aac7363U, 0x232f7aadU,
      0x8bd76559U, 0xc8e9e5c8U,
    ],
  ),
  (
    "lib/utils.lua",
    1005,
    [
      0x1be04b57U, 0x840cf3fbU, 0x40944842U, 0xc2a77cd1U, 0x86c4d2bdU, 0xf290f7b0U,
      0xf190d44fU, 0x15fb4a08U,
    ],
  ),
  (
    "lib/measure.lua",
    2958,
    [
      0xb7035a03U, 0x3bc36c65U, 0xbbeda100U, 0xe3832b11U, 0x60cbfdeeU, 0x82f01d85U,
      0x48e5e6d3U, 0x96d7213fU,
    ],
  ),
  (
    "lib/guidance.lua",
    6187,
    [
      0xe9ba9926U, 0xd6bb687cU, 0x10377d50U, 0x0cb957a4U, 0x5a534606U, 0x924ea0acU,
      0x3248e2eeU, 0x1c78c0dcU,
    ],
  ),
  (
    "lib/destination.lua",
    861,
    [
      0x3f28e1a7U, 0xe6d06352U, 0x146d6bc2U, 0x13bb6f05U, 0x36f65decU, 0x57a1794fU,
      0x3f34285bU, 0xbc90057bU,
    ],
  ),
  (
    "lib/tags.lua",
    3226,
    [
      0xb381372bU, 0x9922657cU, 0x4db41cc8U, 0x4cee73fbU, 0x8e195afbU, 0x6e9eaf1fU,
      0xcd8fcdb8U, 0xf53d22faU,
    ],
  ),
]

///|
fn matches_car_source(
  path : String,
  size : Int32,
  digest : FixedArray[UInt32],
) -> Bool {
  let (length, regular) = @sys.stat_path(path) catch { _ => return false }
  if !regular || length != size.to_int64() {
    return false
  }
  let descriptor = @sys.fileio_open(path, false, false, false, false, false) catch {
    _ => return false
  }
  defer (@sys.fileio_close(descriptor) catch { _ => () })
  let bytes = Buffer()
  let chunk = Bytes::make(8192, 0)
  let mut total = 0
  while total <= size {
    let limit = (size + 1 - total).min(chunk.length())
    let length = @sys.fileio_read(descriptor, chunk, limit.to_int64()).to_int() catch {
      _ => return false
    }
    if length == 0 {
      break
    }
    bytes.write_bytesview(chunk[:length])
    total += length
  }
  total == size && profile_source_sha256(bytes.to_bytes()[:]) == digest
}

///|
fn native_car_source_supported(profile_path : String) -> Bool {
  let resolved = @sys.fs_realpath(profile_path) catch { _ => return false }
  let directory = @path.Path(resolved).dirname().to_string()
  if directory.contains(";") || directory.contains("?") {
    return false
  }
  for index, entry in standard_car_sources {
    let (relative, size, digest) = entry
    let path = if index == 0 {
      profile_path
    } else {
      directory + "/" + relative
    }
    if !matches_car_source(path, size, digest) {
      return false
    }
  }
  true
}

///|
fn use_native_car(
  requested : Bool,
  config : ExtractorConfig,
  mode : @extractor_main.Mode,
) -> Bool {
  requested &&
  (
    (mode == @extractor_main.Off && config.driving_side_index == "off") ||
    (mode == @extractor_main.Always && config.driving_side_index == "on")
  ) &&
  config.location_dependent_data_paths.is_empty() &&
  native_car_source_supported(config.profile_path)
}
