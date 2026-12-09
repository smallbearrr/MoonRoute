// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/phantom_node.hpp

///|
test "phantom node public aggregate types expose their declared fields" {
  let node = PhantomNode::new()
  let candidates : PhantomNodeCandidates = [node]
  let with_distance = PhantomNodeWithDistance::{
    phantom_node: node,
    distance: 12.5,
  }
  let endpoints = PhantomEndpointCandidates::{
    source_phantoms: candidates,
    target_phantoms: candidates,
  }
  let target = PhantomCandidatesToTarget::{
    source_phantoms: candidates,
    target_phantom: node,
  }
  let pair = PhantomEndpoints::{ source_phantom: node, target_phantom: node, }
  assert_true(with_distance.phantom_node == node)
  assert_eq(with_distance.distance, 12.5)
  assert_eq(endpoints.source_phantoms.length(), 1)
  assert_eq(endpoints.target_phantoms.length(), 1)
  assert_eq(target.source_phantoms.length(), 1)
  assert_true(target.target_phantom == node)
  assert_true(pair.source_phantom == node)
  assert_true(pair.target_phantom == node)
}
