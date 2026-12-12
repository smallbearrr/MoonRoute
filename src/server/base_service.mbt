// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/base_service.hpp

///|
pub struct BaseServiceData {
  routing_machine : @osrm_api.OSRM
}

///|
pub fn BaseServiceData::new(
  routing_machine : @osrm_api.OSRM,
) -> BaseServiceData {
  { routing_machine, }
}

///|
pub(open) trait BaseService {
  fn run_query(
    Self,
    prefix_length : Int32,
    query : @ref.Ref[String],
    result : @ref.Ref[@engine_api.ResultT],
  ) -> @base.Status raise
  fn run_json_query(
    Self,
    json_body : String,
    result : @ref.Ref[@engine_api.ResultT],
  ) -> @base.Status raise = _
  fn get_version(Self) -> UInt32
}

///|
impl BaseService with fn run_json_query(_self, _json_body, result) {
  let object : @json.Object = {
    values: {
      "code": @json.Value::String({ value: "NotImplemented", }),
      "message": @json.Value::String({
        value: "This service does not support POST requests with a JSON body.",
      }),
    },
  }
  result.val = JsonObject(object)
  @base.Status::Error
}
