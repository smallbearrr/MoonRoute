// MoonRoute infrastructure, no OSRM source.

///|
test "virtual file table stores replaces lists and removes entries" {
  vfs_clear()
  vfs_put("z", b"last")
  vfs_put("a", b"first")
  vfs_put("a", b"updated")
  assert_eq(vfs_get("a"), Some(b"updated"))
  assert_eq(vfs_list(), ["a", "z"])
  assert_true(vfs_remove("a"))
  assert_false(vfs_remove("a"))
  vfs_clear()
  assert_eq(vfs_list(), [])
}
