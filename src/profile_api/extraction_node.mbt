// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/extraction_node.hpp

///|
pub(all) struct ExtractionNode {
  node : @osmium.Node?
}

///|
pub fn ExtractionNode::new() -> Self {
  { node: None, }
}
