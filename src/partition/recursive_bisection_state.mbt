// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/recursive_bisection_state.hpp, src/partitioner/recursive_bisection_state.cpp

///|
const BISECTION_ID_BITS : Int32 = 32

///|
pub struct RecursiveBisectionState {
  priv graph : BisectionGraph
  priv ids : Array[@base.BisectionID]
  priv mut scc_levels : UInt32
  priv mut cuts : Int64
  priv mut remove_calls : Int64
  priv mut copied_edges : Int64
  priv mut slope_workers : Int32
}

///|
pub fn RecursiveBisectionState::new(graph : BisectionGraph) -> Self {
  {
    graph,
    ids: Array::make(graph.number_of_nodes(), 0U),
    scc_levels: 0U,
    cuts: 0L,
    remove_calls: 0L,
    copied_edges: 0L,
    slope_workers: 1,
  }
}

///|
pub fn RecursiveBisectionState::get_bisection_id(
  self : RecursiveBisectionState,
  original_id : @base.NodeID,
) -> @base.BisectionID {
  self.ids[original_id.reinterpret_as_int()]
}

///|
fn RecursiveBisectionState::set_bisection_id(
  self : RecursiveBisectionState,
  original_id : @base.NodeID,
  bisection_id : @base.BisectionID,
) -> Unit {
  self.ids[original_id.reinterpret_as_int()] = bisection_id
}

///|
/// Splits the range in place and returns the position of the first right node.
/// The mask and edge targets use IDs local to the range. The depth must be
/// at least the SCC depth and less than the bit width of a bisection ID.
pub fn RecursiveBisectionState::apply_bisection(
  self : RecursiveBisectionState,
  begin : NodeIterator,
  end : NodeIterator,
  depth : Int32,
  partition : ArrayView[Bool],
) -> NodeIterator {
  let graph = self.graph
  self.cuts += 1L
  let flag = 1U << (BISECTION_ID_BITS - depth - 1)
  let range = graph.nodes()[begin:end]
  let flags = partition[:range.length()]
  let nodes = range.to_owned()
  for index, node in nodes {
    if flags[index] {
      let original_id = node.value.original_id.reinterpret_as_int()
      self.ids[original_id] = self.ids[original_id] | flag
    }
  }
  // Targets refer to positions in this range before the stable regrouping.
  // Read the accumulated bit so a repeated cut also sees earlier assignments.
  let is_left = FixedArray::makei(nodes.length(), index => {
    (self.get_bisection_id(nodes[index].value.original_id) & flag) == 0U
  })

  let mapping = FixedArray::make(nodes.length(), 0U)
  let mut left_count = 0
  let mut right_count = 0
  for index, node in nodes {
    let left = is_left[index]
    if left {
      mapping[index] = left_count.reinterpret_as_uint()
      left_count += 1
    } else {
      mapping[index] = right_count.reinterpret_as_uint()
      right_count += 1
    }

    let old_end = node.edges_end
    let mut retained_end = old_end
    for edge_index in node.edges_begin..<old_end {
      let target = graph.edges[edge_index].value.target.reinterpret_as_int()
      if left != is_left[target] {
        retained_end = graph.remove_edges(node, edge => {
          left != is_left[edge.value.target.reinterpret_as_int()]
        })
        // Stable compaction writes each retained and removed slot once.
        self.remove_calls += 1L
        self.copied_edges += (old_end - node.edges_begin).to_int64()
        break
      }
    }
    for edge_index in retained_end..<old_end {
      graph.edges[edge_index].graph_index = edge_index
    }
  }
  let center = begin + left_count
  for index, node in nodes {
    let group_begin = if is_left[index] { begin } else { center }
    let position = group_begin + mapping[index].reinterpret_as_int()
    graph.nodes[position] = node
    node.graph_index = position
    remap_bisection_edges(graph, node, mapping)
  }
  center
}

///|
fn remap_bisection_edges(
  graph : BisectionGraph,
  node : BisectionGraphNode,
  mapping : FixedArray[@base.NodeID],
) -> Unit {
  for index in node.edges_begin..<node.edges_end {
    let target = mapping[graph.edges[index].value.target.reinterpret_as_int()]
    graph.edges[index] = {
      value: BisectionEdge::new(target~),
      graph_index: index,
    }
  }
}

///|
priv struct SccSearchFrame {
  node : Int32
  first_edge : @base.EdgeID
  mut next_edge : @base.EdgeID
}

///|
/// Groups the original graph by SCC. The last view collects components at
/// or below the size threshold and is empty when all components are larger.
pub fn RecursiveBisectionState::pre_partition_with_scc(
  self : RecursiveBisectionState,
  small_component_size : Int32,
) -> Array[BisectionGraphView] {
  let graph = TarjanGraphWrapper::new(self.graph)
  let count = graph.get_number_of_nodes()
  let discovery_order = FixedArray::make(count, -1)
  let component_ids = FixedArray::make(count, -1)
  let component_sizes : Array[Int32] = []
  let open_nodes : Array[Int32] = []
  let candidate_roots : Array[Int32] = []
  let search : Array[SccSearchFrame] = []
  let mut next_order = 0
  let enter = (node : Int32) => {
    let edges = graph.get_adjacent_edge_range(node.reinterpret_as_uint())
    discovery_order[node] = next_order
    next_order += 1
    open_nodes.push(node)
    candidate_roots.push(node)
    search.push({
      node,
      first_edge: edges.begin().value(),
      next_edge: edges.end().value(),
    })
  }

  // Path-based SCC search. The candidate roots delimit the still-open
  // components. Edges are visited in reverse order to match stack traversal.
  for root in 0..<count {
    if discovery_order[root] != -1 {
      continue
    }
    enter(root)
    while search.last() is Some(frame) {
      if frame.next_edge != frame.first_edge {
        frame.next_edge -= 1U
        let target = graph.get_target(frame.next_edge).reinterpret_as_int()
        if discovery_order[target] == -1 {
          enter(target)
        } else if component_ids[target] == -1 {
          while candidate_roots.last() is Some(candidate) &&
                discovery_order[candidate] > discovery_order[target] {
            ignore(candidate_roots.pop())
          }
        }
      } else {
        ignore(search.pop())
        if candidate_roots.last() == Some(frame.node) {
          ignore(candidate_roots.pop())
          let mut size = 0
          for ;; {
            let node = open_nodes.pop().unwrap()
            component_ids[node] = component_sizes.length()
            size += 1
            if node == frame.node {
              break
            }
          }
          component_sizes.push(size)
        }
      }
    }
  }
  self.group_sccs(component_ids, component_sizes, small_component_size)
}

///|
fn RecursiveBisectionState::group_sccs(
  self : RecursiveBisectionState,
  component_ids : FixedArray[Int32],
  component_sizes : Array[Int32],
  small_component_size : Int32,
) -> Array[BisectionGraphView] {
  let graph = self.graph
  let small_group = component_sizes.length()
  let groups = component_ids.map(id => {
    if component_sizes[id] <= small_component_size {
      small_group
    } else {
      id
    }
  })
  let group_of = (node : BisectionGraphNode) => {
    groups[node.value.original_id.reinterpret_as_int()]
  }

  let group_sizes = FixedArray::make(small_group + 1, 0)
  let mapping = FixedArray::make(graph.number_of_nodes(), 0U)
  for node in graph.nodes() {
    let original_id = node.value.original_id.reinterpret_as_int()
    let group = group_of(node)
    mapping[original_id] = group_sizes[group].reinterpret_as_uint()
    group_sizes[group] += 1
  }

  // Assign dense positions in component order, with the combined small group last.
  let mut offset = graph.c_begin()
  let views : Array[BisectionGraphView] = []
  let group_offsets = FixedArray::make(group_sizes.length(), 0)
  let group_ranks = FixedArray::make(group_sizes.length(), 0U)
  for group, size in group_sizes {
    group_offsets[group] = offset
    group_ranks[group] = views.length().reinterpret_as_uint()
    if size != 0 || group == small_group {
      views.push(BisectionGraphView::new_range(graph, offset, offset + size))
    }
    offset += size
  }

  // The SCC depth is ceil(log2(view count)), including the final small view.
  let shift = (views.length() - 1).clz()
  self.scc_levels = (BISECTION_ID_BITS - shift).reinterpret_as_uint()
  for node in graph.nodes().to_owned() {
    let original_id = node.value.original_id.reinterpret_as_int()
    let group = group_of(node)
    let position = group_offsets[group] +
      mapping[original_id].reinterpret_as_int()
    graph.nodes[position] = node
    node.graph_index = position
    self.ids[original_id] = if shift == BISECTION_ID_BITS {
      0U
    } else {
      group_ranks[group] << shift
    }
    remap_bisection_edges(graph, node, mapping)
  }
  views
}

///|
/// Returns a read-only view of the IDs indexed by original node ID.
pub fn RecursiveBisectionState::bisection_ids(
  self : RecursiveBisectionState,
) -> ArrayView[@base.BisectionID] {
  self.ids[:]
}

///|
pub fn RecursiveBisectionState::scc_depth(
  self : RecursiveBisectionState,
) -> UInt32 {
  self.scc_levels
}
