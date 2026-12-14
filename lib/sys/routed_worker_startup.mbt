// MoonRoute infrastructure, no OSRM source.

///|
/// Startup state shared only by a parent and the routing workers it forks.
pub struct RoutingWorkerStartup {
  priv mut address : Int64
}
