// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/table_service.hpp, src/server/service/table_service.cpp

///|
pub struct TableService {
  priv base : BaseServiceData
}

///|
pub fn TableService::new(routing_machine : @osrm_api.OSRM) -> TableService {
  { base: BaseServiceData::new(routing_machine), }
}

///|
pub fn TableService::get_version(_self : TableService) -> UInt32 {
  1
}

///|
pub fn TableService::run_query(
  self : TableService,
  prefix_length : Int32,
  query : Ref[String],
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let parsed : Result[@engine_api.TableParameters, String] = parse_service_query(
    prefix_length,
    query.val,
  )
  let params = match parsed {
    Ok(params) => params
    Err(message) => return service_error(object, "InvalidQuery", message)
  }
  self.run_parameters(params, object, result)
}

///|
pub fn TableService::run_json_query(
  self : TableService,
  json_body : String,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  let object = reset_service_json(result)
  let error = Ref("")
  match parse_json_table_parameters(json_body, error) {
    Some(params) => self.run_parameters(params, object, result)
    None => service_error(object, "InvalidQuery", error.val)
  }
}

///|
fn TableService::run_parameters(
  self : TableService,
  params : @engine_api.TableParameters,
  object : @json.Object,
  result : Ref[@engine_api.ResultT],
) -> @base.Status raise {
  if !params.is_valid() {
    return service_error(object, "InvalidOptions", table_options_help(params))
  }
  select_service_format(params.base.format, result)
  self.base.routing_machine.table_with_status(params, result)
}

///|
pub impl BaseService for TableService with fn get_version(self) {
  self.get_version()
}

///|
pub impl BaseService for TableService with fn run_query(
  self,
  prefix_length,
  query,
  result,
) {
  self.run_query(prefix_length, query, result)
}

///|
pub impl BaseService for TableService with fn run_json_query(
  self,
  json_body,
  result,
) {
  self.run_json_query(json_body, result)
}

///|
fn table_options_help(params : @engine_api.TableParameters) -> String {
  let help = route_options_help(params.base)
  if params.scale_factor <= 0.0 {
    "scale_factor must be > 0"
  } else if params.fallback_speed <= 0.0 {
    "fallback_speed must be > 0"
  } else {
    help
  }
}
