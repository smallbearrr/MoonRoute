// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/travel_mode.hpp

///|
pub type TravelMode = Byte

///|
pub const TRAVEL_MODE_INACCESSIBLE : TravelMode = 0

///|
pub const TRAVEL_MODE_DRIVING : TravelMode = 1

///|
pub const TRAVEL_MODE_CYCLING : TravelMode = 2

///|
pub const TRAVEL_MODE_WALKING : TravelMode = 3

///|
pub const TRAVEL_MODE_FERRY : TravelMode = 4

///|
pub const TRAVEL_MODE_TRAIN : TravelMode = 5

///|
pub const TRAVEL_MODE_PUSHING_BIKE : TravelMode = 6

///|
pub const TRAVEL_MODE_STEPS_UP : TravelMode = 8

///|
pub const TRAVEL_MODE_STEPS_DOWN : TravelMode = 9

///|
pub const TRAVEL_MODE_RIVER_UP : TravelMode = 10

///|
pub const TRAVEL_MODE_RIVER_DOWN : TravelMode = 11

///|
pub const TRAVEL_MODE_ROUTE : TravelMode = 12

///|
pub fn travelModeToString(mode : TravelMode) -> String {
  match mode {
    TRAVEL_MODE_INACCESSIBLE => "inaccessible"
    TRAVEL_MODE_DRIVING => "driving"
    TRAVEL_MODE_CYCLING => "cycling"
    TRAVEL_MODE_WALKING => "walking"
    TRAVEL_MODE_FERRY => "ferry"
    TRAVEL_MODE_TRAIN => "train"
    TRAVEL_MODE_PUSHING_BIKE => "pushing bike"
    TRAVEL_MODE_STEPS_UP => "steps up"
    TRAVEL_MODE_STEPS_DOWN => "steps down"
    TRAVEL_MODE_RIVER_UP => "river upstream"
    TRAVEL_MODE_RIVER_DOWN => "river downstream"
    TRAVEL_MODE_ROUTE => "route"
    _ => "other"
  }
}
