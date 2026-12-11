// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/compressed_edge_container.hpp, src/extractor/compressed_edge_container.cpp

///|
pub(all) struct OnewayCompressedEdge {
  node_id : @base.NodeID
  weight : @base.SegmentWeight
  duration : @base.SegmentDuration
}

///|
pub type OnewayEdgeBucket = Array[OnewayCompressedEdge]

///|
pub struct CompressedEdgeContainer {
  priv buckets : Array[OnewayEdgeBucket]
  priv free_list : Array[Int32]
  priv mut clipped_weights : UInt64
  priv edge_to_bucket : Map[@base.EdgeID, Int32]
  priv forward_to_zipped : Map[@base.EdgeID, UInt32]
  priv reverse_to_zipped : Map[@base.EdgeID, UInt32]
  priv mut segment_data : SegmentDataContainerImpl?
}

///|
pub fn CompressedEdgeContainer::new() -> CompressedEdgeContainer {
  let container : CompressedEdgeContainer = {
    buckets: [],
    free_list: [],
    clipped_weights: 0UL,
    edge_to_bucket: Map([]),
    forward_to_zipped: Map([]),
    reverse_to_zipped: Map([]),
    segment_data: None,
  }
  container.increase_free_list()
  container
}

///|
fn CompressedEdgeContainer::increase_free_list(
  self : CompressedEdgeContainer,
) -> Unit {
  let first = self.buckets.length()
  for index in first..<(first + 100) {
    self.buckets.push([])
    self.free_list.push(index)
  }
}

///|
fn CompressedEdgeContainer::allocate_bucket(
  self : CompressedEdgeContainer,
) -> Int32 {
  if self.free_list.is_empty() {
    self.increase_free_list()
  }
  self.free_list.pop().unwrap()
}

///|
fn CompressedEdgeContainer::get_or_create_bucket(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> Int32 {
  match self.edge_to_bucket.get(edge_id) {
    Some(index) => index
    None => {
      let index = self.allocate_bucket()
      self.edge_to_bucket[edge_id] = index
      index
    }
  }
}

///|
fn CompressedEdgeContainer::clip_weight(
  self : CompressedEdgeContainer,
  weight : @base.EdgeWeight,
) -> @base.SegmentWeight {
  let value = weight.value().reinterpret_as_uint()
  if value >= @base.invalid_segment_weight.value() {
    self.clipped_weights += 1UL
    @base.max_segment_weight
  } else {
    @base.to_alias(value)
  }
}

///|
fn CompressedEdgeContainer::clip_duration(
  self : CompressedEdgeContainer,
  duration : @base.EdgeDuration,
) -> @base.SegmentDuration {
  let value = duration.value().reinterpret_as_uint()
  if value >= @base.invalid_segment_duration.value() {
    // Duration clipping contributes to the weight warning count.
    self.clipped_weights += 1UL
    @base.max_segment_duration
  } else {
    @base.to_alias(value)
  }
}

///|
pub fn CompressedEdgeContainer::has_entry_for_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> Bool {
  self.edge_to_bucket.contains(edge_id)
}

///|
pub fn CompressedEdgeContainer::has_zipped_entry_for_forward_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> Bool {
  self.forward_to_zipped.contains(edge_id)
}

///|
pub fn CompressedEdgeContainer::has_zipped_entry_for_reverse_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> Bool {
  self.reverse_to_zipped.contains(edge_id)
}

///|
pub fn CompressedEdgeContainer::get_position_for_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> UInt32 {
  self.edge_to_bucket.get(edge_id).unwrap().reinterpret_as_uint()
}

///|
/// Returns the live bucket with const-reference semantics. Callers must
/// treat the returned array as read-only.
pub fn CompressedEdgeContainer::get_bucket_reference(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> OnewayEdgeBucket raise @base.Exception {
  guard self.edge_to_bucket.get(edge_id) is Some(index) else {
    raise @base.exception("compressed edge bucket missing for edge \{edge_id}")
  }
  self.buckets[index]
}

///|
pub fn CompressedEdgeContainer::get_zipped_position_for_forward_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> UInt32 {
  self.forward_to_zipped.get(edge_id).unwrap()
}

///|
pub fn CompressedEdgeContainer::get_zipped_position_for_reverse_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> UInt32 {
  self.reverse_to_zipped.get(edge_id).unwrap()
}

///|
pub fn CompressedEdgeContainer::initialize_bothway_vector(
  self : CompressedEdgeContainer,
) -> Unit raise {
  let data = SegmentDataContainerImpl::default()
  let capacity = self.buckets.length()
  data.index.reserve_capacity(capacity)
  data.nodes.reserve_capacity(capacity)
  data.forward_weights.reserve(capacity)
  data.reverse_weights.reserve(capacity)
  data.forward_durations.reserve(capacity)
  data.reverse_durations.reserve(capacity)
  data.forward_datasources.reserve_capacity(capacity)
  data.reverse_datasources.reserve_capacity(capacity)
  self.segment_data = Some(data)
}

///|
pub fn CompressedEdgeContainer::zip_edges(
  self : CompressedEdgeContainer,
  forward_edge_id : @base.EdgeID,
  reverse_edge_id : @base.EdgeID,
) -> UInt32 raise {
  let forward_bucket = self.get_bucket_reference(forward_edge_id)
  let reverse_bucket = self.get_bucket_reference(reverse_edge_id)
  let count = forward_bucket.length()
  if count == 0 || count != reverse_bucket.length() {
    raise @base.exception("mismatched geometry lengths")
  }
  for i in 0..<(count - 1) {
    if forward_bucket[i].node_id != reverse_bucket[count - 2 - i].node_id {
      raise @base.exception("mismatched geometry nodes")
    }
  }
  if self.segment_data is None {
    self.initialize_bothway_vector()
  }
  let data = self.segment_data.unwrap()
  let zipped_id = data.index.length().reinterpret_as_uint()
  self.forward_to_zipped[forward_edge_id] = zipped_id
  self.reverse_to_zipped[reverse_edge_id] = zipped_id
  data.index.push(data.nodes.length().reinterpret_as_uint())
  let first_node = reverse_bucket[reverse_bucket.length() - 1]
  data.nodes.push(first_node.node_id)
  data.forward_weights.push_back(@base.invalid_segment_weight)
  data.reverse_weights.push_back(first_node.weight)
  data.forward_durations.push_back(@base.invalid_segment_duration)
  data.reverse_durations.push_back(first_node.duration)
  data.forward_datasources.push(0)
  data.reverse_datasources.push(0)
  for index in 0..<(forward_bucket.length() - 1) {
    let forward_node = forward_bucket[index]
    let reverse_node = reverse_bucket[reverse_bucket.length() - 2 - index]
    data.nodes.push(forward_node.node_id)
    data.forward_weights.push_back(forward_node.weight)
    data.reverse_weights.push_back(reverse_node.weight)
    data.forward_durations.push_back(forward_node.duration)
    data.reverse_durations.push_back(reverse_node.duration)
    data.forward_datasources.push(0)
    data.reverse_datasources.push(0)
  }
  let last_node = forward_bucket[forward_bucket.length() - 1]
  data.nodes.push(last_node.node_id)
  data.forward_weights.push_back(last_node.weight)
  data.reverse_weights.push_back(@base.invalid_segment_weight)
  data.forward_durations.push_back(last_node.duration)
  data.reverse_durations.push_back(@base.invalid_segment_duration)
  data.forward_datasources.push(0)
  data.reverse_datasources.push(0)
  self.segment_data = Some(data)
  zipped_id
}

///|
pub fn CompressedEdgeContainer::to_segment_data(
  self : CompressedEdgeContainer,
) -> SegmentDataContainerImpl raise @base.Exception {
  let data = match self.segment_data {
    Some(data) => data
    None => raise @base.exception("segment data has not been initialized")
  }
  data.index.push(data.nodes.length().reinterpret_as_uint())
  self.segment_data = None
  data
}

///|
pub fn CompressedEdgeContainer::add_uncompressed_edge(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
  target_node : @base.NodeID,
  weight : @base.EdgeWeight,
  duration : @base.EdgeDuration,
) -> Unit {
  let index = self.get_or_create_bucket(edge_id)
  let bucket = self.buckets[index]
  if bucket.is_empty() {
    bucket.push({
      node_id: target_node,
      weight: self.clip_weight(weight),
      duration: self.clip_duration(duration),
    })
  }
}

///|
pub fn CompressedEdgeContainer::compress_edge(
  self : CompressedEdgeContainer,
  surviving_edge_id : @base.EdgeID,
  removed_edge_id : @base.EdgeID,
  via_node_id : @base.NodeID,
  target_node : @base.NodeID,
  weight1 : @base.EdgeWeight,
  weight2 : @base.EdgeWeight,
  duration1 : @base.EdgeDuration,
  duration2 : @base.EdgeDuration,
  node_weight_penalty~ : @base.EdgeWeight = @base.invalid_edge_weight,
  node_duration_penalty~ : @base.EdgeDuration = @base.maximal_edge_duration,
) -> Unit {
  let bucket1_index = self.get_or_create_bucket(surviving_edge_id)
  let bucket1 = self.buckets[bucket1_index]
  if bucket1.is_empty() {
    bucket1.push({
      node_id: via_node_id,
      weight: self.clip_weight(weight1),
      duration: self.clip_duration(duration1),
    })
  }
  if node_weight_penalty != @base.invalid_edge_weight &&
    node_duration_penalty != @base.maximal_edge_duration {
    bucket1.push({
      node_id: via_node_id,
      weight: self.clip_weight(node_weight_penalty),
      duration: self.clip_duration(node_duration_penalty),
    })
  }
  match self.edge_to_bucket.get(removed_edge_id) {
    Some(index) => {
      let bucket2 = self.buckets[index]
      for edge in bucket2 {
        bucket1.push(edge)
      }
      self.edge_to_bucket.remove(removed_edge_id)
      bucket2.clear()
      self.free_list.push(index)
    }
    None =>
      bucket1.push({
        node_id: target_node,
        weight: self.clip_weight(weight2),
        duration: self.clip_duration(duration2),
      })
  }
}

///|
pub fn CompressedEdgeContainer::is_trivial(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> Bool raise @base.Exception {
  self.get_bucket_reference(edge_id).length() == 1
}

///|
pub fn CompressedEdgeContainer::get_first_edge_target_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> @base.NodeID raise @base.Exception {
  self.get_bucket_reference(edge_id)[0].node_id
}

///|
pub fn CompressedEdgeContainer::get_last_edge_target_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> @base.NodeID raise @base.Exception {
  let bucket = self.get_bucket_reference(edge_id)
  bucket[bucket.length() - 1].node_id
}

///|
pub fn CompressedEdgeContainer::get_last_edge_source_id(
  self : CompressedEdgeContainer,
  edge_id : @base.EdgeID,
) -> @base.NodeID raise @base.Exception {
  let bucket = self.get_bucket_reference(edge_id)
  bucket[bucket.length() - 2].node_id
}

///|
pub fn CompressedEdgeContainer::print_statistics(
  self : CompressedEdgeContainer,
) -> Unit {
  let compressed_edges = self.buckets.length().to_uint64()
  let mut compressed_geometries = 0UL
  let mut longest_chain_length = 0
  for bucket in self.buckets {
    let length = bucket.length()
    compressed_geometries += length.to_uint64()
    longest_chain_length = longest_chain_length.max(length)
  }
  if self.clipped_weights > 0UL {
    @base.Log::new(@base.LogWarning)
    .write(
      "Clipped \{self.clipped_weights} segment weights to \{@base.max_segment_weight.value()}",
    )
    .flush()
  }
  let ratio = Float::from_uint64(compressed_edges) /
    Float::from_uint64(compressed_geometries.max(1UL))
  let average = Float::from_uint64(compressed_geometries) /
    Float::from_uint64(compressed_edges.max(1UL))
  @base.Log::new(@base.LogInfo)
  .write(
    "Geometry successfully removed:\n  compressed edges: \{compressed_edges}\n  compressed geometries: \{compressed_geometries}\n  longest chain length: \{longest_chain_length}\n  cmpr ratio: \{ratio}\n  avg chain length: \{average}",
  )
  .flush()
}
