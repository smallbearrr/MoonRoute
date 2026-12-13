// MoonRoute infrastructure, no OSRM source.

///|
priv struct MemoryStream {
  input : Bytes
  max_chunk : Int32
  block_read : @async.Semaphore?
  fragment_interval : Int32
  block_write : @async.Semaphore?
  mut offset : Int32
  writes : Array[Bytes]
  mut closed : Bool
}

///|
fn memory_stream(
  input : Bytes,
  max_chunk~ : Int32 = 8192,
  block_read? : @async.Semaphore,
  fragment_interval~ : Int32 = 0,
  block_write? : @async.Semaphore,
) -> MemoryStream {
  {
    input,
    max_chunk,
    block_read,
    fragment_interval,
    block_write,
    offset: 0,
    writes: [],
    closed: false,
  }
}

///|
impl @http.Transport for MemoryStream with fn read_some(self, max) {
  if self.block_read is Some(gate) {
    gate.acquire()
  }
  if self.offset == self.input.length() {
    return None
  }
  if self.offset > 0 && self.fragment_interval > 0 {
    @async.sleep(self.fragment_interval)
  }
  let end = self.offset +
    max.min(self.max_chunk).min(self.input.length() - self.offset)
  let bytes = self.input[self.offset:end].to_owned()
  self.offset = end
  Some(bytes)
}

///|
impl @http.Transport for MemoryStream with fn write_all(self, data) {
  if self.block_write is Some(gate) {
    gate.acquire()
  }
  self.writes.push(data.to_owned())
}

///|
impl @http.Transport for MemoryStream with fn shutdown_write(self) {
  self.closed = true
}

///|
impl @http.Transport for MemoryStream with fn remote_address(_) {
  "192.0.2.4:12345"
}

///|
fn memory_config(
  max_header_size~ : Int32 = 4096,
  max_body_size~ : UInt64 = 65536,
  max_requests_per_connection~ : Int32 = 512,
  keepalive_timeout~ : Int32 = 0,
) -> @http.ServerConfig {
  @http.ServerConfig::new(
    address="127.0.0.1",
    port=0,
    keepalive_timeout~,
    max_header_size~,
    max_body_size~,
    max_requests_per_connection~,
  )
}

///|
async fn collect_requests(
  stream : MemoryStream,
  config : @http.ServerConfig,
) -> Array[@http.Request] {
  let requests = []
  @http.serve_connection(stream, config, request => {
    requests.push(request)
    @http.Response::new()
  })
  assert_true(stream.closed)
  requests
}

///|
async test "request targets methods and header values reach the handler" {
  let input = b"GET /path?q=%2F%20&raw=%ff HTTP/1.1\r\n" +
    b"uSeR-aGeNt: \tExample client \t\r\nX-Note: first\r\nx-note: second\r\n\r\n" +
    b"POST /submit HTTP/1.1\r\nContent-Type: application/json\r\n" +
    b"Content-Length: 7\r\ncontent-length: 7\r\n\r\n{\"x\":1}" +
    b"PUT /replace HTTP/1.0\r\nConnection: keep-alive\r\n\r\n" +
    b"CUSTOM /custom HTTP/1.0\r\n\r\n"
  let stream = memory_stream(input)
  let requests = collect_requests(stream, memory_config())
  assert_eq(requests.length(), 4)
  let first = requests[0]
  assert_true(first.method is Get)
  assert_eq(first.target, "/path?q=%2F%20&raw=%ff")
  assert_eq(first.version_minor, 1)
  assert_eq(first.remote_address, "192.0.2.4:12345")
  assert_eq(first.headers.get("USER-AGENT"), Some("Example client"))
  assert_eq(first.headers.get("x-note"), Some("first"))
  assert_eq(first.headers.iter().to_array(), [
    ("uSeR-aGeNt", "Example client"),
    ("X-Note", "first"),
    ("x-note", "second"),
  ])
  first.headers.set("X-NOTE", "replacement")
  assert_eq(first.headers.iter().to_array(), [
    ("uSeR-aGeNt", "Example client"),
    ("X-Note", "replacement"),
  ])
  first.headers.remove("X-NOTE")
  assert_eq(first.headers.get("x-note"), None)
  assert_eq(first.body, b"")
  assert_true(requests[1].method is Post)
  assert_eq(requests[1].headers.get("content-type"), Some("application/json"))
  assert_eq(requests[1].body, b"{\"x\":1}")
  assert_true(requests[2].method is Put)
  assert_eq(requests[2].version_minor, 0)
  assert_true(requests[3].method is Other("CUSTOM"))
  assert_eq(requests[3].method.to_string(), "CUSTOM")
}

///|
async test "chunked bodies preserve subsequent requests across read fragments" {
  let input = b"POST /chunked HTTP/1.1\r\nTransfer-Encoding: ChUnKeD\r\nContent-Length: 90000\r\n\r\n" +
    b"A;tag=\"one;two\"\r\n0123456789\r\n2\r\n\x00!\r\n0;last=yes\r\nTrailer-Key: ignored\r\n\r\n" +
    b"GET /next HTTP/1.1\r\nConnection: close\r\n\r\n"
  let full = memory_stream(input)
  let fragmented = memory_stream(input, max_chunk=1)
  for stream in [full, fragmented] {
    let requests = collect_requests(stream, memory_config(max_body_size=12))
    assert_eq(requests.length(), 2)
    assert_eq(requests[0].body, b"0123456789\x00!")
    assert_eq(requests[0].headers.get("Trailer-Key"), None)
    assert_eq(requests[1].target, "/next")
  }
  assert_eq(full.writes, fragmented.writes)
}

///|
async test "header and body limits accept their exact byte boundaries" {
  let head = b"GET / HTTP/1.1\r\nName: \xc3\xa9\r\n\r\n"
  assert_eq(
    collect_requests(
      memory_stream(head),
      memory_config(max_header_size=head.length()),
    ).length(),
    1,
  )
  let oversized_head = memory_stream(head)
  assert_true(
    collect_requests(
      oversized_head,
      memory_config(max_header_size=head.length() - 1),
    ).is_empty(),
  )
  assert_true(oversized_head.writes.is_empty())
  for
    wire in [
      b"POST / HTTP/1.1\r\nContent-Length: 4\r\n\r\n1234", b"POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n2\r\n12\r\n2\r\n34\r\n0\r\n\r\n",
    ] {
    let exact = collect_requests(
      memory_stream(wire),
      memory_config(max_body_size=4),
    )
    assert_eq(exact.length(), 1)
    assert_eq(exact[0].body, b"1234")
    let oversized_body = memory_stream(wire)
    assert_true(
      collect_requests(oversized_body, memory_config(max_body_size=3)).is_empty(),
    )
    assert_true(oversized_body.writes.is_empty())
  }
}

///|
async test "invalid and incomplete requests close without a response" {
  for
    wire in [
      b"", b"GET / HTTP/1.1\r\n", b"GET  / HTTP/1.1\r\n\r\n", b"GET / HTTP/1.9\r\n\r\n",
      b"G\tET / HTTP/1.1\r\n\r\n", b"GET / HTTP/1.1\n\n", b"GET / HTTP/1.1\r\nName: one\r\n two\r\n\r\n",
      b"GET / HTTP/1.1\r\nName : value\r\n\r\n", b"GET / HTTP/1.1\r\nName: \x00\r\n\r\n",
      b"POST / HTTP/1.1\r\nContent-Length: -1\r\n\r\n", b"POST / HTTP/1.1\r\nContent-Length: 18446744073709551616\r\n\r\n",
      b"POST / HTTP/1.1\r\nContent-Length: 2\r\ncontent-length: 1\r\n\r\na", b"POST / HTTP/1.1\r\nContent-Length: 2\r\n\r\na",
      b"POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\nG\r\n", b"POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nab\n0\r\n\r\n",
      b"POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n1;name=\"unfinished\r\na\r\n0\r\n\r\n",
    ] {
    let stream = memory_stream(wire)
    assert_true(collect_requests(stream, memory_config()).is_empty())
    assert_true(stream.writes.is_empty())
  }
}

///|
async test "pipeline responses advertise the remaining request budget" {
  let input = b"GET /one HTTP/1.1\r\n\r\n" +
    b"GET /two HTTP/1.1\r\n\r\n" +
    b"GET /three HTTP/1.1\r\nCoNnEcTiOn: keep-alive, CLOSE\r\n\r\n"
  let stream = memory_stream(input)
  let requests = collect_requests(stream, memory_config())
  assert_eq(requests.map(request => request.target), ["/one", "/two", "/three"])
  assert_eq(stream.writes, [
    b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=512\r\nContent-Length: 0\r\n\r\n",
    b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=511\r\nContent-Length: 0\r\n\r\n",
    b"HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: 0\r\n\r\n",
  ])
  let limited = memory_stream(input)
  assert_eq(
    collect_requests(limited, memory_config(max_requests_per_connection=2)).length(),
    2,
  )
  assert_eq(limited.writes, [
    b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=2\r\nContent-Length: 0\r\n\r\n",
    b"HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: 0\r\n\r\n",
  ])
}

///|
async test "the final persistent response advertises one request before closing" {
  let request = b"GET / HTTP/1.1\r\n\r\n"
  let stream = memory_stream(request.repeat(513), max_chunk=request.length())
  let mut handled = 0
  @http.serve_connection(
    stream,
    memory_config(keepalive_timeout=7),
    _ => {
      handled += 1
      let response = @http.Response::new()
      if handled == 1 {
        response.headers.set("connection", "Keep-Alive")
        response.headers.set("keep-alive", "timeout=7, max=123")
      }
      response
    },
    keep_alive_at_limit=true,
  )
  assert_true(stream.closed)
  assert_eq(handled, 512)
  assert_eq(stream.offset, request.length() * 512)
  assert_eq(stream.writes.length(), 512)
  assert_eq(
    stream.writes[0],
    b"HTTP/1.1 200 OK\r\nconnection: Keep-Alive\r\nkeep-alive: timeout=7, max=123\r\nContent-Length: 0\r\n\r\n",
  )
  assert_eq(
    stream.writes[511],
    b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=7, max=1\r\nContent-Length: 0\r\n\r\n",
  )
}

///|
async test "HTTP old version requires an explicit keep-alive token" {
  let input = b"GET /one HTTP/1.0\r\nConnection: upgrade\r\nconnection: Keep-Alive\r\n\r\n" +
    b"GET /two HTTP/1.0\r\n\r\n" +
    b"GET /skipped HTTP/1.0\r\n\r\n"
  let stream = memory_stream(input)
  assert_eq(
    collect_requests(stream, memory_config(keepalive_timeout=-1)).length(),
    2,
  )
  assert_eq(stream.writes, [
    b"HTTP/1.0 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=-1, max=512\r\nContent-Length: 0\r\n\r\n",
    b"HTTP/1.0 200 OK\r\nConnection: close\r\nContent-Length: 0\r\n\r\n",
  ])
}

///|
async test "serialization preserves field spelling and binary payload bytes" {
  let stream = memory_stream(b"GET / HTTP/1.1\r\nConnection: close\r\n\r\n")
  let body = b"a\x00\x80z".repeat(17500)
  @http.serve_connection(stream, memory_config(), _ => {
    let response = @http.Response::new(status=201)
    response.headers.set("x-First", "one")
    response.headers.set("Content-Disposition", "inline")
    response.headers.set("X-FIRST", "updated")
    response.headers.set("connection", "keep-alive")
    response.headers.set("content-length", "0")
    response.headers.set("Transfer-Encoding", "chunked")
    response.body = body
    response
  })
  assert_eq(stream.writes.length(), 2)
  assert_eq(
    stream.writes[0],
    b"HTTP/1.1 201 Created\r\nx-First: updated\r\nContent-Disposition: inline\r\nConnection: close\r\nContent-Length: 70000\r\n\r\n",
  )
  assert_eq(stream.writes[1], body)
  assert_true(stream.closed)
}

///|
async test "HEAD and payload-free statuses suppress response bytes" {
  let input = b"HEAD /head HTTP/1.1\r\n\r\nGET /empty HTTP/1.1\r\n\r\nGET /hints HTTP/1.1\r\nConnection: close\r\n\r\n"
  let stream = memory_stream(input)
  @http.serve_connection(stream, memory_config(), request => {
    let response = @http.Response::new()
    response.status = match request.target {
      "/head" => 200
      "/empty" => 204
      _ => 103
    }
    response.headers.set("Content-Length", "100")
    response.body = b"hidden"
    response
  })
  assert_eq(stream.writes, [
    b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=512\r\nContent-Length: 6\r\n\r\n",
    b"HTTP/1.1 204 No Content\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=511\r\n\r\n",
    b"HTTP/1.1 103 Early Hints\r\nConnection: close\r\n\r\n",
  ])
}

///|
test "reason phrases include standard statuses" {
  for
    (status, text) in [
      (200, "OK"),
      (204, "No Content"),
      (400, "Bad Request"),
      (405, "Method Not Allowed"),
      (413, "Payload Too Large"),
      (415, "Unsupported Media Type"),
      (500, "Internal Server Error"),
      (999, ""),
    ] {
    assert_eq(@http.reason_phrase(status), text)
  }
}

///|
async test "handler errors use the canonical response and keep the session open" {
  let input = b"GET /error HTTP/1.1\r\n\r\nGET /next HTTP/1.1\r\nConnection: close\r\n\r\n"
  let stream = memory_stream(input)
  @http.serve_connection(stream, memory_config(), request => {
    if request.target == "/error" {
      fail("handler failed")
    }
    @http.Response::new()
  })
  let expected = @http.internal_error_response()
  assert_eq(expected.status, 500)
  assert_eq(
    expected.body,
    b"{\"code\": \"InternalError\",\"message\":\"Internal Server Error\"}",
  )
  assert_eq(
    expected.headers.get("content-type"),
    Some("application/json; charset=UTF-8"),
  )
  assert_eq(stream.writes, [
    @utf8.encode(
      "HTTP/1.1 500 Internal Server Error\r\nContent-Type: application/json; charset=UTF-8\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=512\r\nContent-Length: \{expected.body.length()}\r\n\r\n",
    ),
    expected.body,
    b"HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: 0\r\n\r\n",
  ])
}

///|
async test "deadlines close idle, incomplete and stalled connections" {
  let wire = b"GET / HTTP/1.1\r\n\r\n"
  // The idle read and stalled write wait until their deadlines cancel them.
  let blocked = @async.Semaphore(1, initial_value=0)
  let idle = memory_stream(b"", block_read=blocked)
  // The first byte arrives immediately. Every later byte arrives within one
  // second, but the whole request takes longer than the read deadline.
  let fragmented = memory_stream(wire, max_chunk=1, fragment_interval=250)
  let stalled_write = memory_stream(wire, block_write=blocked)
  let config = memory_config(keepalive_timeout=1)
  // 这里只用作防止测试挂起的上限。
  let requests = @async.with_timeout(60000, () => {
    @async.all([
      () => collect_requests(idle, config),
      () => collect_requests(fragmented, config),
      () => collect_requests(stalled_write, config),
    ])
  })
  assert_eq(requests[0].length(), 0)
  assert_eq(requests[1].length(), 0)
  assert_true(fragmented.offset > 0 && fragmented.offset < wire.length())
  assert_eq(requests[2].length(), 1)
  for stream in [idle, fragmented, stalled_write] {
    assert_true(stream.writes.is_empty())
  }
}
