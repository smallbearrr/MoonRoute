// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/server/connection.cpp

///|
priv struct ConnectionTestStream {
  mut input : Bytes?
  ready : @async.Semaphore?
  on_shutdown : () -> Unit
  writes : Array[Bytes]
  mut closed : Bool
}

///|
impl @http.Transport for ConnectionTestStream with fn read_some(self, _) {
  match self.ready {
    Some(ready) => ready.acquire()
    None => ()
  }
  let input = self.input
  self.input = None
  input
}

///|
impl @http.Transport for ConnectionTestStream with fn write_all(self, data) {
  self.writes.push(data.to_owned())
}

///|
impl @http.Transport for ConnectionTestStream with fn shutdown_write(self) {
  self.closed = true
  (self.on_shutdown)()
}

///|
impl @http.Transport for ConnectionTestStream with fn remote_address(_) {
  "192.0.2.1"
}

///|
async test "connection negotiates compression for nonempty responses" {
  server_test_io_lock.acquire()
  defer server_test_io_lock.release()
  let handler = @server.RequestHandler::new(emit_log=_ => ())
  handler.register_service_handler(Some(StubRequestService::new()))
  let input = b"GET /route/v1/driving/1,2;3,4 HTTP/1.1\r\nAccept-Encoding: deflate, gzip;q=0\r\n\r\n" +
    b"GET /route/v1/driving/1,2;3,4 HTTP/1.1\r\nAccept-Encoding: deflate\r\n\r\n" +
    b"GET /route/v1/driving/1,2;3,4 HTTP/1.1\r\nAccept-Encoding: GZIP\r\n\r\n" +
    b"OPTIONS / HTTP/1.0\r\nAccept-Encoding: gzip\r\n\r\n"
  let stream : ConnectionTestStream = {
    input: Some(input),
    ready: None,
    on_shutdown: () => (),
    writes: [],
    closed: false,
  }
  @async.with_task_group(group => {
    @server.Connection::new(stream, handler, 4096, 65536, 5).start(group)
  })
  assert_true(stream.closed)
  assert_eq(stream.writes.length(), 7)
  for (index, coding) in [(0, "gzip"), (2, "deflate")] {
    let headers = @utf8.decode_lossy(stream.writes[index][:])
    let body = stream.writes[index + 1]
    assert_true(headers.contains("Content-Encoding: \{coding}\r\n"))
    assert_true(headers.contains("Vary: Accept-Encoding\r\n"))
    assert_true(headers.contains("Content-Length: \{body.length()}\r\n"))
    assert_eq(@inflate.gzip_decompress(body[:]), stream.writes[5])
  }
  assert_eq(stream.writes[1], stream.writes[3])
  let uncompressed = @utf8.decode_lossy(stream.writes[4][:])
  assert_false(uncompressed.contains("Content-Encoding:"))
  assert_false(uncompressed.contains("Vary:"))
  let preflight = @utf8.decode_lossy(stream.writes[6][:])
  assert_true(preflight.has_prefix("HTTP/1.1 204 No Content\r\n"))
  assert_true(preflight.contains("Connection: close\r\n"))
  assert_false(preflight.contains("Content-Encoding:"))
  assert_false(preflight.contains("Vary:"))
}

///|
async test "starting an idle connection leaves the caller free to start another" {
  let handler = @server.RequestHandler::new(emit_log=_ => ())
  handler.register_service_handler(Some(StubRequestService::new()))
  let input = b"OPTIONS / HTTP/1.0\r\n\r\n"
  let active_closed = @async.Semaphore(1, initial_value=0)
  let active : ConnectionTestStream = {
    input: Some(input),
    ready: None,
    on_shutdown: () => active_closed.release(),
    writes: [],
    closed: false,
  }
  let idle : ConnectionTestStream = {
    input: Some(input),
    ready: Some(active_closed),
    on_shutdown: () => (),
    writes: [],
    closed: false,
  }
  with_server_test_timeout(() => {
    @async.with_task_group(group => {
      @server.Connection::new(idle, handler, 4096, 65536, 0).start(group)
      @server.Connection::new(active, handler, 4096, 65536, 0).start(group)
    })
  })
  assert_true(idle.closed && active.closed)
  assert_eq(idle.writes.length(), 1)
  assert_eq(idle.writes, active.writes)
}
