// MoonRoute infrastructure, no OSRM source.

///|
test "native virtual table remains available while file routing is disabled" {
  vfs_clear()
  vfs_put("table-only", b"data")
  assert_false(vfs_enabled())
  assert_eq(vfs_get("table-only"), Some(b"data"))
  vfs_clear()
}
