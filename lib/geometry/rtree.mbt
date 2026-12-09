// MoonRoute infrastructure, no OSRM source.

///|
struct TreeNode {
  bounds : Box
  left : Int32
  right : Int32
  entry : Int32
}

///|
pub struct RTree[V] {
  priv entries : Array[(Box, V)]
  priv nodes : Array[TreeNode]
  priv root : Int32
}

///|
fn[V] index_center_x(index : Int32, entries : Array[(Box, V)]) -> Double {
  let bounds = entries[index].0
  (bounds.min_corner.x + bounds.max_corner.x) / 2.0
}

///|
fn[V] sort_indices(
  indices : Array[Int32],
  entries : Array[(Box, V)],
  start : Int32,
  end : Int32,
) -> Unit {
  let mut low = start
  let mut high = end - 1
  if end - start < 2 {
    return
  }
  let pivot_x = index_center_x(indices[start + (end - start) / 2], entries)
  while low <= high {
    while low < end && index_center_x(indices[low], entries) < pivot_x {
      low = low + 1
    }
    while high >= start && index_center_x(indices[high], entries) > pivot_x {
      high = high - 1
    }
    if low <= high {
      let value = indices[low]
      indices[low] = indices[high]
      indices[high] = value
      low = low + 1
      high = high - 1
    }
  }
  if start < high + 1 {
    sort_indices(indices, entries, start, high + 1)
  }
  if low < end {
    sort_indices(indices, entries, low, end)
  }
}

///|
fn[V] build_nodes(
  indices : Array[Int32],
  entries : Array[(Box, V)],
  nodes : Array[TreeNode],
  start : Int32,
  end : Int32,
) -> Int32 {
  let mut union = entries[indices[start]].0
  for i = start + 1; i < end; i = i + 1 {
    union = union.extend_box(entries[indices[i]].0)
  }
  let node_index = nodes.length()
  nodes.push(TreeNode::{ bounds: union, left: -1, right: -1, entry: -1, })
  if end - start == 1 {
    nodes[node_index] = TreeNode::{
      bounds: union,
      left: -1,
      right: -1,
      entry: indices[start],
    }
  } else {
    let middle = start + (end - start) / 2
    let left = build_nodes(indices, entries, nodes, start, middle)
    let right = build_nodes(indices, entries, nodes, middle, end)
    nodes[node_index] = TreeNode::{ bounds: union, left, right, entry: -1, }
  }
  node_index
}

///|
pub fn[V] RTree::build(input : Array[(Box, V)]) -> RTree[V] {
  let entries = input.copy()
  let nodes : Array[TreeNode] = []
  let indices : Array[Int32] = []
  for i = 0; i < entries.length(); i = i + 1 {
    indices.push(i)
  }
  if entries.length() == 0 {
    RTree::{ entries, nodes, root: -1, }
  } else {
    sort_indices(indices, entries, 0, indices.length())
    let root = build_nodes(indices, entries, nodes, 0, indices.length())
    RTree::{ entries, nodes, root, }
  }
}

///|
pub fn[V] RTree::len(self : RTree[V]) -> Int32 {
  self.entries.length()
}

///|
fn[V] collect_matches(
  self : RTree[V],
  node_index : Int32,
  point : Point,
  matches : Array[Int32],
) -> Unit {
  if node_index < 0 {
    return
  }
  let node = self.nodes[node_index]
  if !node.bounds.covers(point) {
    return
  }
  if node.entry >= 0 {
    if self.entries[node.entry].0.covers(point) {
      matches.push(node.entry)
    }
  } else {
    collect_matches(self, node.left, point, matches)
    collect_matches(self, node.right, point, matches)
  }
}

///|
fn sort_matches(matches : Array[Int32], start : Int32, end : Int32) -> Unit {
  let mut low = start
  let mut high = end - 1
  if end - start < 2 {
    return
  }
  let pivot = matches[start + (end - start) / 2]
  while low <= high {
    while low < end && matches[low] < pivot {
      low = low + 1
    }
    while high >= start && matches[high] > pivot {
      high = high - 1
    }
    if low <= high {
      let value = matches[low]
      matches[low] = matches[high]
      matches[high] = value
      low = low + 1
      high = high - 1
    }
  }
  if start < high + 1 {
    sort_matches(matches, start, high + 1)
  }
  if low < end {
    sort_matches(matches, low, end)
  }
}

///|
pub fn[V] RTree::query_covering_point(
  self : RTree[V],
  point : Point,
) -> Array[V] {
  let matches : Array[Int32] = []
  collect_matches(self, self.root, point, matches)
  sort_matches(matches, 0, matches.length())
  let values : Array[V] = []
  for index in matches {
    values.push(self.entries[index].1)
  }
  values
}
