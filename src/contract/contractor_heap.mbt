// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/contractor_heap.hpp

///|
pub type ContractorHeap = @ds.QueryHeap[@base.NodeID, @base.EdgeWeight, Bool]
