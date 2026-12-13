// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/request_handler.hpp, src/server/request_handler.cpp

///|
pub using @http {type Request, type Response}

///|
const ALLOWED_METHODS = "GET, HEAD, POST, OPTIONS"

///|
const JSON_CONTENT_TYPE = "application/json; charset=UTF-8"

///|
pub struct RequestHandler {
  priv mut service_handler : &ServiceHandlerInterface?
  priv emit_log : (@base.Log) -> Unit
}

///|
pub fn RequestHandler::new(
  emit_log~ : (@base.Log) -> Unit = fn(log) { log.flush() },
) -> RequestHandler {
  { service_handler: None, emit_log, }
}

///|
pub fn RequestHandler::register_service_handler(
  self : RequestHandler,
  service_handler : &ServiceHandlerInterface?,
) -> Unit {
  self.service_handler = service_handler
}

///|
pub fn set_cors_headers(response : Response) -> Unit {
  response.headers.set("Access-Control-Allow-Origin", "*")
  response.headers.set("Access-Control-Allow-Methods", ALLOWED_METHODS)
  response.headers.set(
    "Access-Control-Allow-Headers", "X-Requested-With, Content-Type",
  )
}

///|
pub fn set_internal_server_error(response : Response) -> Unit {
  response.status = 500
  set_cors_headers(response)
  response.headers.set("Content-Type", JSON_CONTENT_TYPE)
  response.body = b"{\"code\": \"InternalError\",\"message\":\"Internal Server Error\"}"
}

///|
fn is_json_content_type(value : String) -> Bool {
  let media_type = "application/json"
  let prefix_length = media_type.length()
  value.length() >= prefix_length &&
  value[:prefix_length].equal_ignore_ascii_case(media_type[:])
}

///|
fn compact_json_for_log(body : String) -> String {
  let output = StringBuilder()
  let mut in_string = false
  let mut escaped = false
  for character in body {
    let newline = character == '\n' || character == '\r'
    if in_string {
      output.write_char(if newline { ' ' } else { character })
      if escaped {
        escaped = false
      } else if character == '\\' {
        escaped = true
      } else if character == '"' {
        in_string = false
      }
    } else if character == '"' {
      in_string = true
      output.write_char(character)
    } else if character != ' ' && character != '\t' && !newline {
      output.write_char(character)
    }
  }
  output.to_string()
}

///|
fn request_error(code : String, message : String) -> ResultT {
  let object : @json.Object = { values: {}, }
  service_error(object, code, message) |> ignore
  JsonObject(object)
}

///|
fn invalid_url_error(target : String, position : Int32) -> ResultT {
  let bytes = @utf8.encode(target)
  let start = (position - 3).max(0)
  let end = (position + 3).min(bytes.length())
  let context = @utf8.decode_lossy(bytes[start:end])
  request_error(
    "InvalidUrl",
    "URL string malformed close to position \{position}: \"\{context}\"",
  )
}

///|
fn send_response(result : ResultT, response : Response, status : Int32) -> Unit {
  response.status = status
  set_cors_headers(response)
  match result {
    JsonObject(object) => {
      response.headers.set("Content-Type", JSON_CONTENT_TYPE)
      response.headers.set(
        "Content-Disposition", "inline; filename=\"response.json\"",
      )
      let output = @buffer.Buffer()
      @json.render_bytes(output, object)
      response.body = output.to_bytes()
    }
    FlatBufferBuilder(builder) => {
      response.headers.set(
        "Content-Type", "application/x-flatbuffers;schema=osrm.engine.api.fbresult",
      )
      response.body = builder.finished_bytes()
    }
    String(bytes) => {
      response.headers.set("Content-Type", "application/x-protobuf")
      response.body = bytes
    }
  }
}

///|
fn dispatch_request(
  service : &ServiceHandlerInterface,
  request : Request,
  target : String,
  body : String?,
) -> (ResultT, Int32) raise {
  let (parsed_url, position) = match body {
    Some(_) => parseURLPrefixWithPosition(target)
    None => parseURLWithPosition(target)
  }
  if body is Some(_) &&
    !is_json_content_type(request.headers.get("Content-Type").unwrap_or("")) {
    return (
      request_error(
        "InvalidContentType", "POST requests require a Content-Type of application/json.",
      ),
      415,
    )
  }
  guard parsed_url is Some(url) else {
    return (invalid_url_error(target, position), 400)
  }
  let result : @ref.Ref[ResultT] = @ref.Ref(JsonObject({ values: {}, }))
  let status = match body {
    Some(body) => service.run_json_query(url, body, result)
    None => service.run_query(url, result)
  }
  (result.val, if status is Ok { 200 } else { 400 })
}

///|
fn RequestHandler::log(
  self : RequestHandler,
  level : @base.LogLevel,
  message : String,
) -> Unit {
  let policy = @base.get_instance()
  if !policy.is_mute() && level <= policy.get_level() {
    let log = @base.Log::new(level).write(message)
    (self.emit_log)(log)
  }
}

///|
fn access_log_timestamp() -> String {
  let seconds = (@env.now() / 1000UL).reinterpret_as_int64()
  let timezone = @env.get_env_var("TZ").unwrap_or(":/etc/localtime")
  guard @sys.local_time(timezone, seconds) is Some(time) else { return "-" }
  let two = fn(value : Int32) {
    if value < 10 {
      "0\{value}"
    } else {
      value.to_string()
    }
  }
  "\{two(time.day)}-\{two(time.month)}-\{time.year} \{two(time.hour)}:\{two(time.minute)}:\{two(time.second)}"
}

///|
fn access_log_header(request : Request, name : String) -> String {
  match request.headers.get(name) {
    Some(value) if !value.is_empty() => value
    _ => "-"
  }
}

///|
pub fn RequestHandler::handle_request(
  self : RequestHandler,
  request : Request,
) -> Response {
  let response = @http.Response::new()
  guard self.service_handler is Some(service) else {
    set_internal_server_error(response)
    self.log(LogWarning, "No service handler registered.\n")
    return response
  }
  match request.method {
    Options => {
      response.status = 204
      set_cors_headers(response)
      return response
    }
    Get | Head | Post => ()
    _ => {
      send_response(
        request_error(
          "InvalidMethod", "Method not allowed. Use GET, HEAD, POST, or OPTIONS.",
        ),
        response,
        405,
      )
      response.headers.set("Allow", ALLOWED_METHODS)
      return response
    }
  }
  try {
    let timer = @platform.Timer::start()
    let target = @base.uri_decode(request.target)
    let body = if request.method is Post {
      Some(@utf8.decode_lossy(request.body[:]))
    } else {
      None
    }
    let policy = @base.get_instance()
    let access_log = @env.get_env_var("DISABLE_ACCESS_LOGGING") is None
    let debug_log = policy.get_level() >= LogDebug
    let logged_request = match body {
      Some(body) if !policy.is_mute() &&
        (debug_log || (access_log && policy.get_level() >= LogInfo)) =>
        "\{target} \{compact_json_for_log(body)}"
      _ => target
    }
    self.log(LogDebug, "[req][0] \{logged_request}")
    let (result, status) = dispatch_request(service, request, target, body)
    send_response(result, response, status)
    if access_log && !policy.is_mute() && policy.get_level() >= LogInfo {
      let elapsed = timer.stop().msec()
      let referer = access_log_header(request, "Referer")
      let agent = access_log_header(request, "User-Agent")
      self.log(
        LogInfo,
        "\{access_log_timestamp()} \{elapsed}ms \{request.remote_address} \{referer} \{agent} \{response.status} \{logged_request}",
      )
    }
  } catch {
    @base.DisabledDatasetException(_) as error => {
      send_response(
        request_error("DisabledDataset", error.what()),
        response,
        400,
      )
      self.log(
        LogWarning,
        "[disabled dataset error][0] code: DisabledDataset_\{error.dataset()}, uri: \{request.target}",
      )
    }
    error => {
      set_internal_server_error(response)
      let message = match error {
        @base.Exception(message) | @base.RuntimeError(_, message) => message
        _ => "\{error}"
      }
      self.log(
        LogWarning,
        "[server error][0] code: \{message}, uri: \{request.target}",
      )
    }
  }
  response
}
