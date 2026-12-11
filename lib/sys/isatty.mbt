// MoonRoute infrastructure, no OSRM source.

///|
/// Returns false on targets without a host terminal.
pub fn stdout_isatty() -> Bool {
  stdout_isatty_impl()
}
