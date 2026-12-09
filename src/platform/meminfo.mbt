// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/meminfo.hpp

///|
pub fn peak_ram_used_in_bytes() -> UInt64 {
  @sys.peak_resident_memory_bytes().unwrap_or(0UL)
}

///|
pub fn dump_memory_stats() -> Unit {
  let log = @base.Log::new(LogInfo)
  let peak = match @sys.peak_resident_memory_bytes() {
    Some(bytes) => bytes.to_string()
    None => "<not implemented on Windows>"
  }
  log.write("RAM: peak bytes used: \{peak}").flush()
}
