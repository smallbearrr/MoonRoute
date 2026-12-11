// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/node_data_container.hpp

///|
pub struct EdgeBasedNodeDataContainerImpl {
  priv mut nodes : Array[EdgeBasedNode]
  priv mut annotation_data : Array[NodeBasedEdgeAnnotation]
  priv mut view_lengths : (Int32, Int32)?
}

///|
pub struct EdgeBasedNodeDataContainer {
  priv data : EdgeBasedNodeDataContainerImpl
}

///|
pub struct EdgeBasedNodeDataExternalContainer {
  priv data : EdgeBasedNodeDataContainerImpl
}

///|
pub struct EdgeBasedNodeDataView {
  priv data : EdgeBasedNodeDataContainerImpl
}

///|
pub fn EdgeBasedNodeDataContainerImpl::new(
  number_of_edge_based_nodes~ : Int32 = 0,
  number_of_annotations~ : Int32 = 0,
) -> EdgeBasedNodeDataContainerImpl {
  {
    nodes: Array::make(number_of_edge_based_nodes, default_edge_based_node()),
    annotation_data: Array::make(
      number_of_annotations,
      default_node_annotation(),
    ),
    view_lengths: None,
  }
}

///|
pub fn EdgeBasedNodeDataContainerImpl::from_arrays(
  nodes : Array[EdgeBasedNode],
  annotation_data : Array[NodeBasedEdgeAnnotation],
) -> EdgeBasedNodeDataContainerImpl {
  { nodes, annotation_data, view_lengths: None, }
}

///|
pub fn EdgeBasedNodeDataContainer::new(
  number_of_edge_based_nodes~ : Int32 = 0,
  number_of_annotations~ : Int32 = 0,
) -> EdgeBasedNodeDataContainer {
  {
    data: EdgeBasedNodeDataContainerImpl::new(
      number_of_edge_based_nodes~,
      number_of_annotations~,
    ),
  }
}

///|
pub fn EdgeBasedNodeDataExternalContainer::new(
  number_of_edge_based_nodes~ : Int32 = 0,
  number_of_annotations~ : Int32 = 0,
) -> EdgeBasedNodeDataExternalContainer {
  {
    data: EdgeBasedNodeDataContainerImpl::new(
      number_of_edge_based_nodes~,
      number_of_annotations~,
    ),
  }
}

///|
pub fn EdgeBasedNodeDataView::new(
  nodes : Array[EdgeBasedNode],
  annotation_data : Array[NodeBasedEdgeAnnotation],
) -> EdgeBasedNodeDataView {
  {
    data: {
      nodes,
      annotation_data,
      view_lengths: Some((nodes.length(), annotation_data.length())),
    },
  }
}

///|
pub fn EdgeBasedNodeDataContainer::from_arrays(
  nodes : Array[EdgeBasedNode],
  annotation_data : Array[NodeBasedEdgeAnnotation],
) -> EdgeBasedNodeDataContainer {
  { data: EdgeBasedNodeDataContainerImpl::from_arrays(nodes, annotation_data), }
}

///|
pub fn EdgeBasedNodeDataExternalContainer::from_arrays(
  nodes : Array[EdgeBasedNode],
  annotation_data : Array[NodeBasedEdgeAnnotation],
) -> EdgeBasedNodeDataExternalContainer {
  { data: EdgeBasedNodeDataContainerImpl::from_arrays(nodes, annotation_data), }
}

///|
pub fn EdgeBasedNodeDataContainerImpl::get_geometry_id(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> @base.GeometryID {
  self.get_node(node_id).geometry_id
}

///|
pub fn EdgeBasedNodeDataContainerImpl::get_component_id(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> @base.ComponentID {
  self.get_node(node_id).component_id
}

///|
pub fn EdgeBasedNodeDataContainerImpl::get_travel_mode(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> TravelMode {
  self.get_annotation(self.get_node(node_id).annotation_id).travel_mode
}

///|
pub fn EdgeBasedNodeDataContainerImpl::is_left_hand_driving(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> Bool {
  self.get_annotation(self.get_node(node_id).annotation_id).is_left_hand_driving
}

///|
pub fn EdgeBasedNodeDataContainerImpl::is_segregated(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> Bool {
  self.get_node(node_id).segregated
}

///|
pub fn EdgeBasedNodeDataContainerImpl::get_name_id(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> @base.StringViewID {
  self.get_annotation(self.get_node(node_id).annotation_id).string_view_id
}

///|
pub fn EdgeBasedNodeDataContainerImpl::get_class_data(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> ClassData {
  self.get_annotation(self.get_node(node_id).annotation_id).classes
}

///|
fn EdgeBasedNodeDataContainerImpl::data_lengths(
  self : EdgeBasedNodeDataContainerImpl,
) -> (Int32, Int32) {
  self.view_lengths.unwrap_or(
    (self.nodes.length(), self.annotation_data.length()),
  )
}

///|
pub fn EdgeBasedNodeDataContainerImpl::number_of_nodes(
  self : EdgeBasedNodeDataContainerImpl,
) -> @base.NodeID {
  let (count, _) = self.data_lengths()
  count.to_uint()
}

///|
pub fn EdgeBasedNodeDataContainerImpl::number_of_annotations(
  self : EdgeBasedNodeDataContainerImpl,
) -> @base.AnnotationID {
  let (_, count) = self.data_lengths()
  count.to_uint()
}

///|
pub fn EdgeBasedNodeDataContainerImpl::get_node(
  self : EdgeBasedNodeDataContainerImpl,
  node_id : @base.NodeID,
) -> EdgeBasedNode {
  let (count, _) = self.data_lengths()
  self.nodes[:count][node_id.to_int()]
}

///|
pub fn EdgeBasedNodeDataContainerImpl::get_annotation(
  self : EdgeBasedNodeDataContainerImpl,
  annotation : @base.AnnotationID,
) -> NodeBasedEdgeAnnotation {
  let (_, count) = self.data_lengths()
  self.annotation_data[:count][annotation.to_int()]
}

///|
pub fn EdgeBasedNodeDataContainer::get_geometry_id(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> @base.GeometryID {
  self.data.get_geometry_id(node_id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::get_geometry_id(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> @base.GeometryID {
  self.data.get_geometry_id(node_id)
}

///|
pub fn EdgeBasedNodeDataView::get_geometry_id(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> @base.GeometryID {
  self.data.get_geometry_id(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::get_component_id(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> @base.ComponentID {
  self.data.get_component_id(node_id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::get_component_id(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> @base.ComponentID {
  self.data.get_component_id(node_id)
}

///|
pub fn EdgeBasedNodeDataView::get_component_id(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> @base.ComponentID {
  self.data.get_component_id(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::get_travel_mode(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> TravelMode {
  self.data.get_travel_mode(node_id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::get_travel_mode(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> TravelMode {
  self.data.get_travel_mode(node_id)
}

///|
pub fn EdgeBasedNodeDataView::get_travel_mode(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> TravelMode {
  self.data.get_travel_mode(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::is_left_hand_driving(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> Bool {
  self.data.is_left_hand_driving(node_id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::is_left_hand_driving(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> Bool {
  self.data.is_left_hand_driving(node_id)
}

///|
pub fn EdgeBasedNodeDataView::is_left_hand_driving(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> Bool {
  self.data.is_left_hand_driving(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::is_segregated(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> Bool {
  self.data.is_segregated(node_id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::is_segregated(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> Bool {
  self.data.is_segregated(node_id)
}

///|
pub fn EdgeBasedNodeDataView::is_segregated(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> Bool {
  self.data.is_segregated(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::get_name_id(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> @base.StringViewID {
  self.data.get_name_id(node_id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::get_name_id(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> @base.StringViewID {
  self.data.get_name_id(node_id)
}

///|
pub fn EdgeBasedNodeDataView::get_name_id(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> @base.StringViewID {
  self.data.get_name_id(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::get_class_data(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> ClassData {
  self.data.get_class_data(node_id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::get_class_data(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> ClassData {
  self.data.get_class_data(node_id)
}

///|
pub fn EdgeBasedNodeDataView::get_class_data(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> ClassData {
  self.data.get_class_data(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::number_of_nodes(
  self : EdgeBasedNodeDataContainer,
) -> @base.NodeID {
  self.data.number_of_nodes()
}

///|
pub fn EdgeBasedNodeDataExternalContainer::number_of_nodes(
  self : EdgeBasedNodeDataExternalContainer,
) -> @base.NodeID {
  self.data.number_of_nodes()
}

///|
pub fn EdgeBasedNodeDataView::number_of_nodes(
  self : EdgeBasedNodeDataView,
) -> @base.NodeID {
  self.data.number_of_nodes()
}

///|
pub fn EdgeBasedNodeDataContainer::number_of_annotations(
  self : EdgeBasedNodeDataContainer,
) -> @base.AnnotationID {
  self.data.number_of_annotations()
}

///|
pub fn EdgeBasedNodeDataExternalContainer::number_of_annotations(
  self : EdgeBasedNodeDataExternalContainer,
) -> @base.AnnotationID {
  self.data.number_of_annotations()
}

///|
pub fn EdgeBasedNodeDataView::number_of_annotations(
  self : EdgeBasedNodeDataView,
) -> @base.AnnotationID {
  self.data.number_of_annotations()
}

///|
pub fn EdgeBasedNodeDataContainer::get_node(
  self : EdgeBasedNodeDataContainer,
  node_id : @base.NodeID,
) -> EdgeBasedNode {
  self.data.get_node(node_id)
}

///|
/// Gives the edge-based graph factory the node resizing access of a friend.
pub fn EdgeBasedNodeDataContainer::resize_nodes(
  self : EdgeBasedNodeDataContainer,
  count : Int32,
) -> Unit {
  let nodes = self.data.nodes
  if count < nodes.length() {
    nodes.truncate(count)
  } else {
    for _ in nodes.length()..<count {
      nodes.push(default_edge_based_node())
    }
  }
}

///|
/// Gives the edge-based graph factory friend access to the node metadata.
pub fn EdgeBasedNodeDataContainer::set_node_metadata(
  self : EdgeBasedNodeDataContainer,
  id : Int32,
  geometry_id : @base.GeometryID,
  annotation_id : @base.AnnotationID,
  segregated : Bool,
) -> Unit {
  self.data.nodes[id] = {
    ..self.data.nodes[id],
    geometry_id,
    annotation_id,
    segregated,
  }
}

///|
pub fn EdgeBasedNodeDataExternalContainer::get_node(
  self : EdgeBasedNodeDataExternalContainer,
  node_id : @base.NodeID,
) -> EdgeBasedNode {
  self.data.get_node(node_id)
}

///|
pub fn EdgeBasedNodeDataView::get_node(
  self : EdgeBasedNodeDataView,
  node_id : @base.NodeID,
) -> EdgeBasedNode {
  self.data.get_node(node_id)
}

///|
pub fn EdgeBasedNodeDataContainer::get_annotation(
  self : EdgeBasedNodeDataContainer,
  id : @base.AnnotationID,
) -> NodeBasedEdgeAnnotation {
  self.data.get_annotation(id)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::get_annotation(
  self : EdgeBasedNodeDataExternalContainer,
  id : @base.AnnotationID,
) -> NodeBasedEdgeAnnotation {
  self.data.get_annotation(id)
}

///|
pub fn EdgeBasedNodeDataView::get_annotation(
  self : EdgeBasedNodeDataView,
  id : @base.AnnotationID,
) -> NodeBasedEdgeAnnotation {
  self.data.get_annotation(id)
}

///|
pub fn EdgeBasedNodeDataContainer::renumber(
  self : EdgeBasedNodeDataContainer,
  permutation : ArrayView[Int32],
) -> Unit {
  @base.inplace_permutation(self.data.nodes, permutation)
}

///|
pub fn EdgeBasedNodeDataContainerImpl::read(
  self : EdgeBasedNodeDataContainerImpl,
  reader : (@base.AnnotationID, @base.NodeID) -> (
    Array[EdgeBasedNode],
    Array[NodeBasedEdgeAnnotation],
  ) raise,
) -> Unit raise {
  let (nodes, annotations) = reader(
    self.number_of_annotations(),
    self.number_of_nodes(),
  )
  if self.view_lengths is Some((node_count, annotation_count)) {
    check_archive_view_capacity(nodes.length(), node_count)
    check_archive_view_capacity(annotations.length(), annotation_count)
    nodes.blit_to(self.nodes)
    annotations.blit_to(self.annotation_data)
    self.view_lengths = Some((nodes.length(), annotations.length()))
  } else {
    self.nodes = nodes
    self.annotation_data = annotations
  }
}

///|
pub fn EdgeBasedNodeDataContainerImpl::write(
  self : EdgeBasedNodeDataContainerImpl,
  writer : (ArrayView[EdgeBasedNode], ArrayView[NodeBasedEdgeAnnotation]) -> Unit raise,
) -> Unit raise {
  let (node_count, annotation_count) = self.data_lengths()
  writer(self.nodes[:node_count], self.annotation_data[:annotation_count])
}

///|
pub fn EdgeBasedNodeDataContainer::read(
  self : EdgeBasedNodeDataContainer,
  reader : (@base.AnnotationID, @base.NodeID) -> (
    Array[EdgeBasedNode],
    Array[NodeBasedEdgeAnnotation],
  ) raise,
) -> Unit raise {
  self.data.read(reader)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::read(
  self : EdgeBasedNodeDataExternalContainer,
  reader : (@base.AnnotationID, @base.NodeID) -> (
    Array[EdgeBasedNode],
    Array[NodeBasedEdgeAnnotation],
  ) raise,
) -> Unit raise {
  self.data.read(reader)
}

///|
pub fn EdgeBasedNodeDataView::read(
  self : EdgeBasedNodeDataView,
  reader : (@base.AnnotationID, @base.NodeID) -> (
    Array[EdgeBasedNode],
    Array[NodeBasedEdgeAnnotation],
  ) raise,
) -> Unit raise {
  self.data.read(reader)
}

///|
pub fn EdgeBasedNodeDataContainer::write(
  self : EdgeBasedNodeDataContainer,
  writer : (ArrayView[EdgeBasedNode], ArrayView[NodeBasedEdgeAnnotation]) -> Unit raise,
) -> Unit raise {
  self.data.write(writer)
}

///|
pub fn EdgeBasedNodeDataExternalContainer::write(
  self : EdgeBasedNodeDataExternalContainer,
  writer : (ArrayView[EdgeBasedNode], ArrayView[NodeBasedEdgeAnnotation]) -> Unit raise,
) -> Unit raise {
  self.data.write(writer)
}

///|
pub fn EdgeBasedNodeDataView::write(
  self : EdgeBasedNodeDataView,
  writer : (ArrayView[EdgeBasedNode], ArrayView[NodeBasedEdgeAnnotation]) -> Unit raise,
) -> Unit raise {
  self.data.write(writer)
}

///|
fn default_edge_based_node() -> EdgeBasedNode {
  {
    geometry_id: @base.GeometryID::default(),
    component_id: { id: @base.INVALID_COMPONENTID, is_tiny: false, },
    annotation_id: 0,
    segregated: false,
  }
}

///|
fn default_node_annotation() -> NodeBasedEdgeAnnotation {
  {
    string_view_id: @base.EMPTY_STRINGVIEWID,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: INVALID_CLASS_DATA,
    travel_mode: TRAVEL_MODE_INACCESSIBLE,
    is_left_hand_driving: false,
  }
}
