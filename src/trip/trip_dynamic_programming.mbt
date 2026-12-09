// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/trip/trip_dynamic_programming.hpp

///|
pub fn dynamic_programming_trip(
  number_of_locations : Int32,
  dist_table : @ds.DistTableWrapper[@base.EdgeDuration],
) -> Array[@base.NodeID] {
  if number_of_locations == 0 {
    return []
  }
  let n = number_of_locations
  let mask_count = 1 << n
  let dp : Array[@base.EdgeDuration] = []
  for _ in 0..<(mask_count * n) {
    dp.push(@base.invalid_edge_duration)
  }
  let idx = fn(mask, i) { mask * n + i }
  dp[idx(1, 0)] = @base.to_alias(0)

  for mask in 1..<mask_count {
    if (mask & 1) != 0 {
      for i in 0..<n {
        if (mask & (1 << i)) != 0 {
          let current = dp[idx(mask, i)]
          if current != @base.invalid_edge_duration {
            for j in 0..<n {
              if (mask & (1 << j)) == 0 {
                let edge = dist_table.get(i.to_uint(), j.to_uint())
                if edge != @base.invalid_edge_duration {
                  let next_mask = mask | (1 << j)
                  let candidate = current + edge
                  let destination = idx(next_mask, j)
                  if candidate < dp[destination] {
                    dp[destination] = candidate
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  let full_mask = mask_count - 1
  let mut best_cost = @base.invalid_edge_duration
  let mut best_end = -1
  for i in 0..<n {
    let value = dp[idx(full_mask, i)]
    if value != @base.invalid_edge_duration {
      let back = dist_table.get(i.to_uint(), 0)
      if back != @base.invalid_edge_duration {
        let total = value + back
        if total < best_cost {
          best_cost = total
          best_end = i
        }
      }
    }
  }

  if best_end < 0 {
    let fallback : Array[@base.NodeID] = []
    for i in 0..<n {
      fallback.push(i.to_uint())
    }
    return fallback
  }

  let route : Array[@base.NodeID] = []
  for _ in 0..<n {
    route.push(0)
  }
  let mut mask = full_mask
  let mut current = best_end
  route[n - 1] = current.to_uint()
  let mut position = n - 1
  while position > 0 {
    let previous_mask = mask ^ (1 << current)
    let mut found_previous = -1
    for previous in 0..<n {
      if (previous_mask & (1 << previous)) != 0 {
        let previous_value = dp[idx(previous_mask, previous)]
        if previous_value != @base.invalid_edge_duration {
          let edge = dist_table.get(previous.to_uint(), current.to_uint())
          if edge != @base.invalid_edge_duration &&
            previous_value + edge == dp[idx(mask, current)] {
            found_previous = previous
            break
          }
        }
      }
    }
    route[position - 1] = found_previous.to_uint()
    current = found_previous
    mask = previous_mask
    position -= 1
  }
  route
}
