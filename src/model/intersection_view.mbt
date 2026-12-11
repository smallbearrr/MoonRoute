// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/intersection/intersection_view.hpp, src/extractor/intersection/intersection.cpp

///|
/// A road viewed from an incoming edge at the intersection.
#derive(Eq, Debug)
pub(all) struct IntersectionViewData {
  eid : @base.EdgeID
  initial_bearing : Double
  perceived_bearing : Double
  segment_length : Double
  entry_allowed : Bool
  angle : Double
}

///|
pub fn IntersectionViewData::new(
  geometry : IntersectionEdgeGeometry,
  entry_allowed : Bool,
  angle : Double,
) -> IntersectionViewData {
  {
    eid: geometry.eid,
    initial_bearing: geometry.initial_bearing,
    perceived_bearing: geometry.perceived_bearing,
    segment_length: geometry.segment_length,
    entry_allowed,
    angle,
  }
}

///|
pub type Base[T] = Array[T]

///|
pub fn IntersectionViewData::compare_by_angle(
  self : IntersectionViewData,
  other : IntersectionViewData,
) -> Bool {
  self.angle < other.angle
}

///|
/// Roads ordered from the U-turn through sharp right to sharp left.
pub type IntersectionShape = Array[IntersectionEdgeGeometry]

///|
/// Roads in intersection order with entry permissions and turn angles.
pub type IntersectionView = Array[IntersectionViewData]

///|
/// Geometry required by the operations shared by shapes and views.
pub(open) trait EnableShapeOps {
  fn edge_geometry(Self) -> IntersectionEdgeGeometry
}

///|
/// Turn information required by operations on intersection views.
pub(open) trait EnableIntersectionOps: EnableShapeOps {
  fn view_data(Self) -> IntersectionViewData
}

///|
pub impl EnableShapeOps for IntersectionEdgeGeometry with fn edge_geometry(self) {
  self
}

///|
pub impl EnableShapeOps for IntersectionViewData with fn edge_geometry(self) {
  {
    eid: self.eid,
    initial_bearing: self.initial_bearing,
    perceived_bearing: self.perceived_bearing,
    segment_length: self.segment_length,
  }
}

///|
pub impl EnableIntersectionOps for IntersectionViewData with fn view_data(self) {
  self
}

///|
pub fn[Road : EnableIntersectionOps] make_compare_angular_deviation(
  angle : Double,
) -> (Road, Road) -> Bool {
  (lhs, rhs) => {
    @geo.angular_deviation(lhs.view_data().angle, angle) <
    @geo.angular_deviation(rhs.view_data().angle, angle)
  }
}

///|
pub fn[Road : EnableShapeOps] make_extract_lanes_for_road(
  graph : NodeBasedDynamicGraph,
) -> (Road) -> Byte {
  road => {
    let edge = get_edge_data(graph, road.edge_geometry().eid)
    edge.flags.road_classification.get_number_of_lanes()
  }
}

///|
fn[Road] minimum_road_index(
  roads : ArrayView[Road],
  less : (Road, Road) -> Bool raise?,
) -> Int32? raise? {
  if roads.is_empty() {
    return None
  }
  let mut best = 0
  for index in 1..<roads.length() {
    if less(roads[index], roads[best]) {
      best = index
    }
  }
  Some(best)
}

///|
/// Returns the index of the first road closest to the given bearing.
pub fn[Road : EnableShapeOps] find_closest_bearing(
  roads : ArrayView[Road],
  base_bearing : Double,
) -> Int32? {
  minimum_road_index(roads, (lhs, rhs) => {
    @geo.angular_deviation(lhs.edge_geometry().perceived_bearing, base_bearing) <
    @geo.angular_deviation(rhs.edge_geometry().perceived_bearing, base_bearing)
  })
}

///|
pub fn[Road : EnableShapeOps] find_eid(
  roads : ArrayView[Road],
  eid : @base.EdgeID,
) -> Int32? {
  roads.search_by(road => road.edge_geometry().eid == eid)
}

///|
/// Returns the largest projected value of a nonempty intersection.
pub fn[Road, Value : Compare] find_maximum(
  roads : ArrayView[Road],
  converter : (Road) -> Value raise?,
) -> Value raise? {
  let mut maximum = converter(roads[0])
  for road in roads {
    let value = converter(road)
    if maximum < value {
      maximum = value
    }
  }
  maximum
}

///|
pub fn[Road] count(
  roads : ArrayView[Road],
  detector : (Road) -> Bool raise?,
) -> Int32 raise? {
  roads.count_if(detector)
}

///|
/// Returns the index of the first turn closest to the given angle.
pub fn[Road : EnableIntersectionOps] find_closest_turn(
  roads : ArrayView[Road],
  angle : Double,
) -> Int32? {
  minimum_road_index(roads, make_compare_angular_deviation(angle))
}

///|
/// Returns the index of the closest turn among roads the filter accepts.
/// The filter returns true for roads to ignore.
pub fn[Road : EnableIntersectionOps] find_closest_turn_filtered(
  roads : ArrayView[Road],
  angle : Double,
  filter : (Road) -> Bool raise?,
) -> Int32? raise? {
  let compare = make_compare_angular_deviation(angle)
  let candidate = minimum_road_index(roads, (lhs, rhs) => {
    let filtered_lhs = filter(lhs)
    let filtered_rhs = filter(rhs)
    let closer = compare(lhs, rhs)
    if filtered_lhs == filtered_rhs {
      closer
    } else {
      filtered_rhs
    }
  })
  match candidate {
    Some(index) if !filter(roads[index]) => Some(index)
    _ => None
  }
}

///|
pub fn[Road : EnableIntersectionOps] valid(roads : ArrayView[Road]) -> Bool {
  if roads.is_empty() {
    return false
  }
  for index in 1..<roads.length() {
    if roads[index].view_data().compare_by_angle(roads[index - 1].view_data()) {
      return false
    }
  }
  roads[0].view_data().angle < 2.220446049250313e-16
}

///|
pub fn[Road] get_uturn_road(roads : ArrayView[Road]) -> Road {
  roads[0]
}

///|
pub fn[Road] get_rightmost_road(roads : ArrayView[Road]) -> Road {
  if roads.length() > 1 {
    roads[1]
  } else {
    get_uturn_road(roads)
  }
}

///|
pub fn[Road] get_leftmost_road(roads : ArrayView[Road]) -> Road {
  if roads.length() > 1 {
    roads[roads.length() - 1]
  } else {
    get_uturn_road(roads)
  }
}

///|
pub fn[Road] is_obstacle(roads : ArrayView[Road]) -> Bool {
  roads.length() == 2
}

///|
pub fn[Road : EnableIntersectionOps] is_dead_end(
  roads : ArrayView[Road],
) -> Bool {
  for index in 1..<roads.length() {
    if roads[index].view_data().entry_allowed {
      return false
    }
  }
  true
}

///|
pub fn[Road : EnableIntersectionOps] count_enterable(
  roads : ArrayView[Road],
) -> Int32 {
  count(roads, road => road.view_data().entry_allowed)
}

///|
pub fn[Road : EnableIntersectionOps] count_non_enterable(
  roads : ArrayView[Road],
) -> Int32 {
  roads.length() - count_enterable(roads)
}

///|
pub fn[Road : EnableIntersectionOps] has_all_valid_entries(
  roads : ArrayView[Road],
) -> Bool {
  roads.all(road => road.view_data().entry_allowed)
}
