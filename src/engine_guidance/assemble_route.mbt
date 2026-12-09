// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/assemble_route.hpp, src/engine/guidance/assemble_route.cpp

///|
pub fn assembleRoute(route_legs : ArrayView[RouteLeg]) -> Route {
  let mut distance = 0.0
  let mut duration = 0.0
  let mut weight = 0.0
  for leg in route_legs {
    distance = distance + leg.distance
  }
  for leg in route_legs {
    duration = duration + leg.duration
  }
  for leg in route_legs {
    weight = weight + leg.weight
  }
  Route::{ distance, duration, weight, }
}
