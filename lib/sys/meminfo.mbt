// MoonRoute infrastructure, no OSRM source.

///|
/// Return the process's peak resident memory in bytes. `None` indicates
/// Windows or a target without host memory statistics. A failed native system
/// call returns `Some(0UL)`.
pub fn peak_resident_memory_bytes() -> UInt64? {
  peak_resident_memory_bytes_impl()
}
