// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/tarjan_scc.hpp

///|
pub(open) trait TarjanGraph {
  fn get_number_of_nodes(Self) -> Int32
  fn get_adjacent_edge_range(Self, @base.NodeID) -> ArrayView[@base.EdgeID]
  fn get_target(Self, @base.EdgeID) -> @base.NodeID
}

///|
struct TarjanStackFrame {
  node : @base.NodeID
  parent : @base.NodeID
  mut next_edge : Int32
  mut edges : ArrayView[@base.EdgeID]
  mut entered : Bool
}

///|
pub struct TarjanSCC[Graph] {
  graph : Graph
  mut components_index : Array[UInt32]
  mut component_size_vector : Array[UInt32]
  mut size_one_counter : Int32
}

///|
pub fn[Graph : TarjanGraph] TarjanSCC::new(graph : Graph) -> TarjanSCC[Graph] {
  let count = graph.get_number_of_nodes()
  let components_index = Array::make(count, @base.SPECIAL_NODEID)
  { graph, components_index, component_size_vector: [], size_one_counter: 0, }
}

///|
pub fn[Graph : TarjanGraph] TarjanSCC::run(self : TarjanSCC[Graph]) -> Unit {
  let node_count = self.graph.get_number_of_nodes()
  let index = Array::make(node_count, 0xffffffffU)
  let low_link = Array::make(node_count, 0xffffffffU)
  let on_stack = Array::make(node_count, false)
  let tarjan_stack : Array[@base.NodeID] = []
  let recursion_stack : Array[TarjanStackFrame] = []
  let mut next_index = 0U
  self.component_size_vector = []
  self.components_index = Array::make(node_count, @base.SPECIAL_NODEID)
  for start = 0; start < node_count; start = start + 1 {
    let start_node = start.to_uint()
    if self.components_index[start] == @base.SPECIAL_NODEID {
      recursion_stack.push({
        node: start_node,
        parent: start_node,
        next_edge: 0,
        edges: [],
        entered: false,
      })
    }
    while !recursion_stack.is_empty() {
      let top = recursion_stack.length() - 1
      if !recursion_stack[top].entered {
        let node = recursion_stack[top].node.to_int()
        if index[node] != 0xffffffffU {
          ignore(recursion_stack.pop())
          continue
        }
        index[node] = next_index
        low_link[node] = next_index
        next_index += 1U
        on_stack[node] = true
        tarjan_stack.push(node.to_uint())
        recursion_stack[top].edges = self.graph.get_adjacent_edge_range(
          node.to_uint(),
        )
        recursion_stack[top].entered = true
      }
      let node = recursion_stack[top].node
      if recursion_stack[top].next_edge < recursion_stack[top].edges.length() {
        let edge_id = recursion_stack[top].edges[recursion_stack[top].next_edge]
        recursion_stack[top].next_edge += 1
        let target = self.graph.get_target(edge_id)
        let target_index = target.to_int()
        if index[target_index] == 0xffffffffU {
          recursion_stack.push({
            node: target,
            parent: node,
            next_edge: 0,
            edges: [],
            entered: false,
          })
        } else if on_stack[target_index] &&
          index[target_index] < low_link[node.to_int()] {
          low_link[node.to_int()] = index[target_index]
        }
      } else {
        let frame = recursion_stack.pop().unwrap()
        let node_index = frame.node.to_int()
        let parent_index = frame.parent.to_int()
        if frame.node != frame.parent &&
          low_link[node_index] < low_link[parent_index] {
          low_link[parent_index] = low_link[node_index]
        }
        if low_link[node_index] == index[node_index] {
          let mut size = 0U
          let mut member = @base.SPECIAL_NODEID
          while member != frame.node {
            member = tarjan_stack.pop().unwrap()
            on_stack[member.to_int()] = false
            self.components_index[member.to_int()] = self.component_size_vector
              .length()
              .to_uint()
            size += 1U
          }
          self.component_size_vector.push(size)
        }
      }
    }
  }
  self.size_one_counter = 0
  for size in self.component_size_vector {
    if size == 1U {
      self.size_one_counter += 1
    }
  }
}

///|
pub fn[Graph : TarjanGraph] TarjanSCC::get_number_of_components(
  self : TarjanSCC[Graph],
) -> Int32 {
  self.component_size_vector.length()
}

///|
pub fn[Graph : TarjanGraph] TarjanSCC::get_size_one_count(
  self : TarjanSCC[Graph],
) -> Int32 {
  self.size_one_counter
}

///|
pub fn[Graph : TarjanGraph] TarjanSCC::get_component_size(
  self : TarjanSCC[Graph],
  component_id : UInt32,
) -> UInt32 {
  self.component_size_vector[component_id.to_int()]
}

///|
pub fn[Graph : TarjanGraph] TarjanSCC::get_component_id(
  self : TarjanSCC[Graph],
  node : @base.NodeID,
) -> UInt32 {
  self.components_index[node.to_int()]
}
