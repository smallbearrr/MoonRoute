// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/server/request_handler.cpp

///|
priv struct StubRequestService {
  get_queries : Array[@server.ParsedURL]
  post_queries : Array[@server.ParsedURL]
  post_bodies : Array[String]
  status : @base.Status
}

///|
fn StubRequestService::new(status~ : @base.Status = Ok) -> StubRequestService {
  { get_queries: [], post_queries: [], post_bodies: [], status, }
}

///|
fn StubRequestService::answer(
  self : StubRequestService,
  result : Ref[@server.ResultT],
) -> @base.Status {
  let code : @json.Value = String({ value: "Ok", })
  result.val = JsonObject({ values: { "code": code }, })
  self.status
}

///|
impl @server.ServiceHandlerInterface for StubRequestService with fn run_query(
  self,
  url,
  result,
) {
  self.get_queries.push(url)
  self.answer(result)
}

///|
impl @server.ServiceHandlerInterface for StubRequestService with fn run_json_query(
  self,
  url,
  body,
  result,
) {
  self.post_queries.push(url)
  self.post_bodies.push(body)
  self.answer(result)
}

///|
fn StubRequestService::query_count(self : StubRequestService) -> Int32 {
  self.get_queries.length() + self.post_queries.length()
}

///|
fn make_request(
  verb : @http.Method,
  target : String,
  content_type~ : String = "",
  body~ : String = "",
) -> @server.Request {
  let headers = @http.Headers::new()
  if !content_type.is_empty() {
    headers.set("Content-Type", content_type)
  }
  {
    method: verb,
    target,
    headers,
    version_minor: 1,
    body: @utf8.encode(body),
    remote_address: "127.0.0.1",
  }
}

///|
fn body_of(response : @server.Response) -> String {
  @utf8.decode_lossy(response.body[:])
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/without_a_service_handler_every_request_is_an_internal_error" {
  let handler = @server.RequestHandler::new()
  let reply = handler.handle_request(
    make_request(Get, "/route/v1/driving/1,2;3,4"),
  )
  assert_eq(reply.status, 500)
  assert_eq(reply.headers.get("Access-Control-Allow-Origin"), Some("*"))
  assert_true(body_of(reply).contains("InternalError"))
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/cors_preflight_is_answered_without_a_body" {
  let handler = @server.RequestHandler::new()
  let stub = StubRequestService::new()
  handler.register_service_handler(Some(stub))
  let reply = handler.handle_request(make_request(Options, "/route/v1/driving"))
  assert_eq(reply.status, 204)
  assert_eq(
    reply.headers.get("Access-Control-Allow-Methods"),
    Some("GET, HEAD, POST, OPTIONS"),
  )
  assert_true(reply.body.is_empty())
  assert_eq(stub.query_count(), 0)
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/methods_other_than_get_head_post_are_rejected" {
  let handler = @server.RequestHandler::new()
  let stub = StubRequestService::new()
  handler.register_service_handler(Some(stub))
  let methods : Array[@http.Method] = [Put, Delete, Patch]
  for verb in methods {
    let reply = handler.handle_request(
      make_request(verb, "/route/v1/driving/1,2;3,4"),
    )
    assert_eq(reply.status, 405)
    assert_eq(reply.headers.get("Allow"), Some("GET, HEAD, POST, OPTIONS"))
    assert_true(body_of(reply).contains("InvalidMethod"))
  }
  assert_eq(stub.query_count(), 0)
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/head_is_handled_like_get" {
  let handler = @server.RequestHandler::new()
  let stub = StubRequestService::new()
  handler.register_service_handler(Some(stub))
  let reply = handler.handle_request(
    make_request(Head, "/route/v1/driving/1,2;3,4"),
  )
  assert_eq(reply.status, 200)
  assert_eq(stub.get_queries.length(), 1)
  assert_eq(stub.get_queries[0].service, "route")
  assert_eq(stub.get_queries[0].query, "1,2;3,4")
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/post_requires_a_json_content_type" {
  let handler = @server.RequestHandler::new()
  let stub = StubRequestService::new()
  handler.register_service_handler(Some(stub))
  let body = "{\"coordinates\": [[1,2],[3,4]]}"
  let rejected = handler.handle_request(
    make_request(Post, "/route/v1/driving", content_type="text/plain", body~),
  )
  assert_eq(rejected.status, 415)
  assert_true(body_of(rejected).contains("InvalidContentType"))
  let missing = handler.handle_request(
    make_request(Post, "/route/v1/driving", body~),
  )
  assert_eq(missing.status, 415)
  assert_eq(stub.query_count(), 0)
  let accepted = handler.handle_request(
    make_request(
      Post,
      "/route/v1/driving",
      content_type="Application/JSON; charset=utf-8",
      body~,
    ),
  )
  assert_eq(accepted.status, 200)
  assert_eq(stub.post_queries.length(), 1)
  assert_eq(stub.post_queries[0].service, "route")
  assert_eq(stub.post_queries[0].profile, "driving")
  assert_true(stub.post_queries[0].query.is_empty())
  assert_eq(stub.post_bodies[0], body)
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/post_url_must_not_carry_a_query" {
  let handler = @server.RequestHandler::new()
  let stub = StubRequestService::new()
  handler.register_service_handler(Some(stub))
  let reply = handler.handle_request(
    make_request(
      Post,
      "/route/v1/driving/1,2;3,4",
      content_type="application/json",
      body="{\"coordinates\": [[1,2],[3,4]]}",
    ),
  )
  assert_eq(reply.status, 400)
  assert_true(body_of(reply).contains("InvalidUrl"))
  assert_eq(stub.query_count(), 0)
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/a_failing_query_maps_to_bad_request" {
  let handler = @server.RequestHandler::new()
  handler.register_service_handler(Some(StubRequestService::new(status=Error)))
  let post = handler.handle_request(
    make_request(
      Post,
      "/route/v1/driving",
      content_type="application/json",
      body="{\"coordinates\": [[1,2],[3,4]]}",
    ),
  )
  assert_eq(post.status, 400)
  let get = handler.handle_request(
    make_request(Get, "/route/v1/driving/1,2;3,4"),
  )
  assert_eq(get.status, 400)
}

///|
fn capture_request_log(request : @server.Request) -> String {
  let policy = @base.get_instance()
  let was_mute = policy.is_mute()
  let original_level = policy.get_level()
  let disabled = @env.get_env_var("DISABLE_ACCESS_LOGGING")
  @env.unset_env_var("DISABLE_ACCESS_LOGGING")
  policy.unmute()
  policy.set_level(LogInfo)
  defer {
    policy.set_level(original_level)
    if was_mute {
      policy.mute()
    }
    if disabled is Some(value) {
      @env.set_env_var("DISABLE_ACCESS_LOGGING", value)
    }
  }
  let captured = StringBuilder()
  let handler = @server.RequestHandler::new(emit_log=log => {
    if log.level == LogInfo || log.level == LogDebug {
      captured.write_string(log.prefix)
      captured.write_string(log.content())
      captured.write_char('\n')
    }
  })
  handler.register_service_handler(Some(StubRequestService::new()))
  handler.handle_request(request) |> ignore
  captured.to_string()
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/post_bodies_are_logged_on_a_single_line" {
  let log = capture_request_log(
    make_request(
      Post,
      "/route/v1/driving",
      content_type="application/json",
      body="not\njson\r\nhere",
    ),
  )
  assert_true(log.contains("notjsonhere"))
  assert_false(log.contains("not\njson"))
  let with_string = capture_request_log(
    make_request(
      Post,
      "/route/v1/driving",
      content_type="application/json",
      body="{ \"exclude\": [ \"toll road\" ] }",
    ),
  )
  assert_true(with_string.contains("{\"exclude\":[\"toll road\"]}"))
  let with_escapes = capture_request_log(
    make_request(
      Post,
      "/route/v1/driving",
      content_type="application/json",
      body="{ \"exclude\": [ \"a\\\"b\\\\c d\" ] }",
    ),
  )
  assert_true(with_escapes.contains("{\"exclude\":[\"a\\\"b\\\\c d\"]}"))
}

///|
test "unit_tests/server/request_handler.cpp::server_request_handler/a_deeply_nested_post_body_does_not_crash_the_logger" {
  let body = "{\"coordinates\":" +
    "[".repeat(1000000) +
    "]".repeat(1000000) +
    "}"
  let log = capture_request_log(
    make_request(
      Post,
      "/route/v1/driving",
      content_type="application/json",
      body~,
    ),
  )
  assert_false(log.is_empty())
}
