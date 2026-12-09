// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/route_leg.hpp

///|
pub(all) struct RouteLeg {
  mut distance : Double
  mut duration : Double
  mut weight : Double
  mut summary : String
  mut steps : Array[RouteStep]
}
