// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/server.hpp

///|
// The dataset fixture runs synchronous work on the same event loop as these tests.
let server_test_io_lock : @async.Mutex = @async.Mutex()

///|
async fn with_server_test_timeout(run : async () -> Unit) -> Unit {
  server_test_io_lock.acquire()
  defer server_test_io_lock.release()
  // Start the watchdog after the fixture has finished its synchronous work.
  @async.with_timeout(60000, run)
}

///|
async fn read_server_reply(client : @socket.Tcp) -> (String, Bytes) {
  let headers = @buffer.Buffer()
  while !@utf8.decode_lossy(headers.to_bytes()[:]).has_suffix("\r\n\r\n") {
    headers.write_bytesview(client.read_exactly(1)[:])
  }
  let text = @utf8.decode_lossy(headers.to_bytes()[:])
  let mut length = 0
  for line in text.split("\r\n") {
    if line.has_prefix("Content-Length: ") {
      length = @string.parse_int(line[16:])
    }
  }
  (text, client.read_exactly(length))
}

///|
async test "server dispatches connections with compression version and request limits" {
  let server = @server.Server::create_server(
    "127.0.0.1", 0, 4U, 0, 4096U, 65536UL,
  )
  defer server.stop()
  let service = StubRequestService::new()
  server.register_service_handler(Some(service))
  with_server_test_timeout(() => {
    @async.with_task_group(group => {
      let running = group.spawn(() => server.run())
      let client = @socket.Tcp::connect(
        @socket.Addr::parse(server.local_address()),
      )
      defer client.close()
      client.write(
        b"GET /route/v1/driving/1,2;3,4 HTTP/1.0\r\nConnection: keep-alive\r\nAccept-Encoding: gzip\r\n\r\n",
      )
      let (headers, body) = read_server_reply(client)
      assert_true(headers.has_prefix("HTTP/1.1 200 OK\r\n"))
      assert_true(headers.contains("Content-Encoding: gzip\r\n"))
      assert_eq(@inflate.gzip_decompress(body[:]), b"{\"code\":\"Ok\"}")
      let post = @socket.Tcp::connect(
        @socket.Addr::parse(server.local_address()),
      )
      defer post.close()
      post.write(
        b"POST /route/v1/driving HTTP/1.1\r\nConnection: close\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}",
      )
      let (_, post_body) = read_server_reply(post)
      assert_eq(post_body, @inflate.gzip_decompress(body[:]))
      assert_eq(post.read_some(), None)
      for remaining in 1..<512 {
        client.write(b"OPTIONS / HTTP/1.1\r\n\r\n")
        let (headers, body) = read_server_reply(client)
        assert_true(headers.has_prefix("HTTP/1.1 204 No Content\r\n"))
        assert_true(headers.contains("Connection: keep-alive\r\n"))
        assert_true(
          headers.contains("Keep-Alive: timeout=0, max=\{512 - remaining}\r\n"),
        )
        assert_true(body.is_empty())
      }
      assert_eq(client.read_some(), None)
      assert_eq(service.query_count(), 2)
      server.stop()
      running.wait()
    })
  })
}

///|
async test "server constructor binds immediately and stop before run closes the listener" {
  let server = @server.Server::new("127.0.0.1", 0, 1U, 0, 4096U, 1024UL)
  defer server.stop()
  let address = @socket.Addr::parse(server.local_address())
  let blocker = @http.Server::start(
    @http.ServerConfig::new(
      address="127.0.0.1",
      port=0,
      keepalive_timeout=0,
      max_header_size=4096,
      max_body_size=1024,
    ),
  )
  defer blocker.stop()
  let occupied = @socket.Addr::parse(blocker.local_address())
  let duplicate_failed = try {
    let duplicate = @server.Server::new(
      "127.0.0.1",
      occupied.port(),
      1U,
      0,
      4096U,
      1024UL,
    )
    duplicate.stop()
    false
  } catch {
    @base.Exception(_) => true
  }
  assert_true(duplicate_failed)
  server.stop()
  server.stop()
  server.run()
  let refused = try {
    let late = @socket.Tcp::connect(address)
    late.close()
    false
  } catch {
    _ => true
  }
  assert_true(refused)
}

///|
async test "server accepts active connections beside idle clients and stops idle reads" {
  let server = @server.Server::new("127.0.0.1", 0, 1U, 0, 4096U, 1024UL)
  defer server.stop()
  server.register_service_handler(Some(StubRequestService::new()))
  with_server_test_timeout(() => {
    @async.with_task_group(group => {
      let running = group.spawn(() => server.run())
      let address = @socket.Addr::parse(server.local_address())
      let idle = @socket.Tcp::connect(address)
      defer idle.close()
      let active = @socket.Tcp::connect(address)
      defer active.close()
      active.write(b"OPTIONS / HTTP/1.0\r\n\r\n")
      let (headers, body) = read_server_reply(active)
      assert_true(headers.has_prefix("HTTP/1.1 204 No Content\r\n"))
      assert_true(body.is_empty())
      assert_eq(active.read_some(), None)
      server.stop()
      running.wait()
      assert_eq(idle.read_some(), None)
    })
  })
}

///|
async test "server distributes concurrent requests across port-reuse listeners" {
  let first = @server.Server::new("127.0.0.1", 0, 1U, 0, 4096U, 1024UL)
  defer first.stop()
  let first_address = @socket.Addr::parse(first.local_address())
  let second = @server.Server::new(
    "127.0.0.1",
    first_address.port(),
    1U,
    0,
    4096U,
    1024UL,
  )
  defer second.stop()
  let first_service = StubRequestService::new()
  let second_service = StubRequestService::new()
  first.register_service_handler(Some(first_service))
  second.register_service_handler(Some(second_service))
  with_server_test_timeout(() => {
    @async.with_task_group(group => {
      let first_running = group.spawn(() => first.run())
      let second_running = group.spawn(() => second.run())
      let address = @socket.Addr::parse(first.local_address())
      let finished = @async.Semaphore(64, initial_value=0)
      let responses : Array[(String, Bytes)] = []
      for _ in 0..<64 {
        group.spawn_bg(() => {
          let client = @socket.Tcp::connect(address)
          defer client.close()
          client.write(
            b"GET /route/v1/driving/1,2;3,4 HTTP/1.0\r\nConnection: close\r\n\r\n",
          )
          let (headers, body) = read_server_reply(client)
          assert_true(headers.has_prefix("HTTP/1.1 200 OK\r\n"))
          responses.push((headers, body))
          finished.release()
        })
      }
      for _ in 0..<64 {
        finished.acquire()
      }
      assert_eq(responses.length(), 64)
      let (expected_headers, expected_body) = responses[0]
      for index in 1..<responses.length() {
        let (headers, body) = responses[index]
        assert_eq(headers, expected_headers)
        assert_eq(body, expected_body)
      }
      assert_eq(first_service.query_count() + second_service.query_count(), 64)
      assert_true(first_service.query_count() > 0)
      assert_true(second_service.query_count() > 0)
      first.stop()
      second.stop()
      first_running.wait()
      second_running.wait()
    })
  })
}
