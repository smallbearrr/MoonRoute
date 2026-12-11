// MoonRoute infrastructure, no OSRM source.

///|
test "native virtual table remains available while file routing is disabled" {
  vfs_clear()
  vfs_put("table-only", b"data")
  assert_false(vfs_enabled())
  assert_eq(vfs_get("table-only"), Some(b"data"))
  vfs_clear()
}

///|
async test "realpath resolves a symlink and reports a missing path" {
  let directory = "lib/sys/.test-realpath-\{@sys.shm_process_id()}"
  @fs.mkdir(directory)
  defer @fs.remove(directory, recursive=true)
  let target = directory + "/target"
  @fs.write_text(target, "data")
  let link = directory + "/link"
  @fs.symlink(link, target="target")
  assert_eq(@sys.fs_realpath(link), @fs.realpath(target))

  let missing = directory + "/missing"
  let error = try {
    ignore(@sys.fs_realpath(missing))
    None
  } catch {
    @base.Exception::Exception(message) => Some(message)
    error => raise error
  }
  let prefix = "cannot resolve path '\{missing}' (errno 2): "
  let message = error.unwrap()
  assert_true(message.has_prefix(prefix))
  assert_true(message.length() > prefix.length())
}
