// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/trip/trip_brute_force.hpp

///|
pub fn return_distance(
  dist_table : @ds.DistTableWrapper[@base.EdgeDuration],
  location_order : Array[@base.NodeID],
  min_route_dist : @base.EdgeDuration,
  number_of_locations : Int32,
) -> @base.EdgeDuration {
  let mut route_dist = @base.to_alias(0)
  let mut current_index = 0
  while current_index < location_order.length() && route_dist < min_route_dist {
    let next_index = (current_index + 1) % number_of_locations
    let edge_weight = dist_table.get(
      location_order[current_index],
      location_order[next_index],
    )
    if edge_weight == @base.invalid_edge_duration {
      return @base.invalid_edge_duration
    }
    route_dist = route_dist + edge_weight
    current_index += 1
  }
  route_dist
}

///|
fn next_permutation(values : Array[@base.NodeID]) -> Bool {
  let length = values.length()
  let mut pivot = length - 2
  while pivot >= 0 && values[pivot] >= values[pivot + 1] {
    pivot -= 1
  }
  if pivot < 0 {
    return false
  }
  let mut successor = length - 1
  while values[successor] <= values[pivot] {
    successor -= 1
  }
  let pivot_value = values[pivot]
  values[pivot] = values[successor]
  values[successor] = pivot_value
  let mut left = pivot + 1
  let mut right = length - 1
  while left < right {
    let value = values[left]
    values[left] = values[right]
    values[right] = value
    left += 1
    right -= 1
  }
  true
}

///|
pub fn brute_force_trip(
  number_of_locations : Int32,
  dist_table : @ds.DistTableWrapper[@base.EdgeDuration],
) -> Array[@base.NodeID] {
  let node_order : Array[@base.NodeID] = []
  for i in 0..<number_of_locations {
    node_order.push(i.to_uint())
  }
  let mut route = node_order.copy()
  let mut min_route_dist = @base.invalid_edge_duration
  let mut more_permutations = true
  while more_permutations {
    let new_distance = return_distance(
      dist_table, node_order, min_route_dist, number_of_locations,
    )
    if new_distance < min_route_dist {
      min_route_dist = new_distance
      route = node_order.copy()
    }
    more_permutations = next_permutation(node_order)
  }
  route
}
