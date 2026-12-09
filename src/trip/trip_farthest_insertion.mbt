// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/trip/trip_farthest_insertion.hpp

///|
pub type NodeIDIter = Int32

///|
pub fn get_shortest_round_trip(
  new_loc : @base.NodeID,
  dist_table : @ds.DistTableWrapper[@base.EdgeDuration],
  number_of_locations : Int32,
  route : Array[@base.NodeID],
) -> (@base.EdgeDuration, NodeIDIter) {
  ignore(number_of_locations)
  let mut min_trip_distance = @base.invalid_edge_duration
  let mut next_insert_point_candidate = 0
  for index in 0..<route.length() {
    let next_index = (index + 1) % route.length()
    let from_node = route[index]
    let to_node = route[next_index]
    let dist_from = dist_table.get(from_node, new_loc)
    let dist_to = dist_table.get(new_loc, to_node)
    if dist_from != @base.invalid_edge_duration &&
      dist_to != @base.invalid_edge_duration {
      let trip_distance = dist_from +
        dist_to -
        dist_table.get(from_node, to_node)
      if trip_distance < min_trip_distance {
        min_trip_distance = trip_distance
        next_insert_point_candidate = next_index
      }
    }
  }
  (min_trip_distance, next_insert_point_candidate)
}

///|
pub fn find_route(
  number_of_locations : Int32,
  dist_table : @ds.DistTableWrapper[@base.EdgeDuration],
  start1 : @base.NodeID,
  start2 : @base.NodeID,
) -> Array[@base.NodeID] {
  let route : Array[@base.NodeID] = [start1, start2]
  let visited : Array[Bool] = []
  for _ in 0..<number_of_locations {
    visited.push(false)
  }
  visited[start1.to_int()] = true
  visited[start2.to_int()] = true

  for _ in 2..<number_of_locations {
    let mut farthest_distance = @base.to_alias(-2147483648)
    let mut next_node = -1
    let mut next_insert_point = 0
    for id in 0..<number_of_locations {
      if !visited[id] {
        let (insert_distance, insert_point) = get_shortest_round_trip(
          id.to_uint(),
          dist_table,
          number_of_locations,
          route,
        )
        if insert_distance > farthest_distance {
          farthest_distance = insert_distance
          next_node = id
          next_insert_point = insert_point
        }
      }
    }
    if next_node >= 0 {
      visited[next_node] = true
      route.insert(next_insert_point, next_node.to_uint())
    }
  }
  route
}

///|
pub fn two_opt_trip(
  route : Array[@base.NodeID],
  dist_table : @ds.DistTableWrapper[@base.EdgeDuration],
) -> Array[@base.NodeID] {
  if route.length() < 4 {
    return route.copy()
  }
  let result = route.copy()
  let route_size = result.length()
  let mut improved = true
  while improved {
    improved = false
    let forward : Array[@base.EdgeDuration] = []
    let prefix_delta : Array[Int64] = [0L]
    let prefix_invalid_reverse : Array[Int32] = [0]
    for edge_index in 0..<route_size {
      let from = result[edge_index]
      let to = result[(edge_index + 1) % route_size]
      let edge_forward = dist_table.get(from, to)
      if edge_forward == @base.invalid_edge_duration {
        return result
      }
      let edge_reverse = dist_table.get(to, from)
      forward.push(edge_forward)
      prefix_delta.push(prefix_delta.last().unwrap())
      prefix_invalid_reverse.push(prefix_invalid_reverse.last().unwrap())
      if edge_reverse == @base.invalid_edge_duration {
        prefix_invalid_reverse[edge_index + 1] += 1
      } else {
        prefix_delta[edge_index + 1] += @base.from_alias(edge_reverse).to_int64() -
          @base.from_alias(edge_forward).to_int64()
      }
    }

    let mut i = 0
    while i + 2 < route_size && !improved {
      let a = result[i]
      let b = result[(i + 1) % route_size]
      let mut k = i + 2
      while k < route_size {
        if !(i == 0 && k + 1 == route_size) {
          let c = result[k]
          let d = result[(k + 1) % route_size]
          let ac = dist_table.get(a, c)
          let bd = dist_table.get(b, d)
          if ac != @base.invalid_edge_duration &&
            bd != @base.invalid_edge_duration {
            let invalid_reverse_edges = prefix_invalid_reverse[k] -
              prefix_invalid_reverse[i + 1]
            if invalid_reverse_edges == 0 {
              let interior_delta = prefix_delta[k] - prefix_delta[i + 1]
              let boundary_delta = @base.from_alias(ac).to_int64() +
                @base.from_alias(bd).to_int64() -
                @base.from_alias(forward[i]).to_int64() -
                @base.from_alias(forward[k]).to_int64()
              if boundary_delta + interior_delta < 0L {
                let mut left = i + 1
                let mut right = k
                while left < right {
                  let value = result[left]
                  result[left] = result[right]
                  result[right] = value
                  left += 1
                  right -= 1
                }
                improved = true
                break
              }
            }
          }
        }
        k += 1
      }
      i += 1
    }
  }
  result
}

///|
pub fn farthest_insertion_trip(
  number_of_locations : Int32,
  dist_table : @ds.DistTableWrapper[@base.EdgeDuration],
) -> Array[@base.NodeID] {
  let table = dist_table.get_table()
  let mut farthest_index = 1
  for index in 2..<table.length() {
    if table[index] > table[farthest_index] {
      farthest_index = index
    }
  }
  let start1 = (farthest_index / number_of_locations).to_uint()
  let start2 = (farthest_index % number_of_locations).to_uint()
  find_route(number_of_locations, dist_table, start1, start2)
}
