// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/base_result.hpp

///|
pub(all) enum ResultT {
  JsonObject(@json.Object)
  String(Bytes)
  FlatBufferBuilder(@flatbuffers.Builder)
}
