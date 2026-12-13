// MoonRoute infrastructure, no OSRM source.

///|
async test "loopback handles GET and POST and stops an idle connection" {
  let server = @http.Server::start(
    @http.ServerConfig::new(
      address="127.0.0.1",
      port=0,
      keepalive_timeout=0,
      max_header_size=4096,
      max_body_size=1024,
    ),
  ) catch {
    @http.HttpError(message) as error => {
      // A sandbox can deny socket creation or binding even on loopback.
      if message.contains("Operation not permitted") ||
        message.contains("Permission denied") ||
        message.contains("Access is denied") {
        return
      }
      raise error
    }
  }
  defer server.stop()
  // 这里只用作防止测试挂起的上限。
  @async.with_timeout(60000, () => {
    @async.with_task_group(group => {
      let running = group.spawn(() => {
        server.run(request => {
          assert_eq(request.remote_address, "127.0.0.1")
          let response = @http.Response::new()
          response.body = if request.method is Post {
            request.body
          } else {
            b"hello"
          }
          response
        })
      })
      let client = @socket.Tcp::connect(
        @socket.Addr::parse(server.local_address()),
      )
      defer client.close()
      client.write(b"GET / HTTP/1.1\r\nHost: localhost\r\n\r\n")
      let get = b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=512\r\nContent-Length: 5\r\n\r\nhello"
      assert_eq(client.read_exactly(get.length()), get)
      client.write(
        b"POST / HTTP/1.1\r\nHost: localhost\r\nContent-Length: 4\r\n\r\n\x00abc",
      )
      let post = b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\nKeep-Alive: timeout=0, max=511\r\nContent-Length: 4\r\n\r\n\x00abc"
      assert_eq(client.read_exactly(post.length()), post)
      server.stop()
      server.stop()
      running.wait()
      assert_eq(client.read_some(), None)
    })
  })
}

///|
async test "connection handlers complete and failures leave the listener available" {
  let server = @http.Server::start(
    @http.ServerConfig::new(
      address="127.0.0.1",
      port=0,
      keepalive_timeout=0,
      max_header_size=4096,
      max_body_size=1024,
    ),
  )
  defer server.stop()
  // 这里只用作防止测试挂起的上限。
  @async.with_timeout(60000, () => {
    let handled = Ref(0)
    @async.with_task_group(group => {
      let running = group.spawn(() => {
        server.serve_transports(stream => {
          handled.val += 1
          assert_eq(stream.remote_address(), "127.0.0.1")
          if handled.val == 1 {
            fail("Connection handler failed")
          }
          assert_eq(stream.read_some(1), Some(b"p"))
          stream.write_all(b"pong"[:])
        })
      })
      let address = @socket.Addr::parse(server.local_address())
      let first = @socket.Tcp::connect(address)
      defer first.close()
      assert_eq(first.read_some(), None)
      let second = @socket.Tcp::connect(address)
      defer second.close()
      second.write(b"p")
      assert_eq(second.read_exactly(4), b"pong")
      assert_eq(second.read_some(), None)
      assert_eq(handled.val, 2)
      server.stop()
      running.wait()
      let refused = try {
        let late = @socket.Tcp::connect(address)
        late.close()
        false
      } catch {
        _ => true
      }
      assert_true(refused)
      assert_eq(handled.val, 2)
    })
  })
}

///|
async test "stopping connection handlers cancels idle reads and finishes active work" {
  let server = @http.Server::start(
    @http.ServerConfig::new(
      address="127.0.0.1",
      port=0,
      keepalive_timeout=0,
      max_header_size=4096,
      max_body_size=1024,
    ),
  )
  defer server.stop()
  // 这里只用作防止测试挂起的上限。
  @async.with_timeout(60000, () => {
    let entered = Ref(0)
    let entered_signal = @async.Semaphore(1, initial_value=0)
    let active_signal = @async.Semaphore(1, initial_value=0)
    let release = @async.Semaphore(1, initial_value=0)
    let finished = Ref(false)
    @async.with_task_group(group => {
      let running = group.spawn(() => {
        server.serve_transports(stream => {
          entered.val += 1
          if entered.val == 1 {
            entered_signal.release()
            stream.read_some(4) |> ignore
          } else {
            assert_eq(stream.read_some(1), Some(b"p"))
            active_signal.release()
            release.acquire()
            stream.write_all(b"done"[:])
            finished.val = true
          }
        })
      })
      let address = @socket.Addr::parse(server.local_address())
      let idle = @socket.Tcp::connect(address)
      defer idle.close()
      entered_signal.acquire()
      let client = @socket.Tcp::connect(address)
      defer client.close()
      client.write(b"p")
      active_signal.acquire()
      server.stop()
      server.stop()
      assert_false(finished.val)
      release.release()
      assert_eq(client.read_exactly(4), b"done")
      running.wait()
      assert_true(finished.val)
      assert_eq(idle.read_some(), None)
      assert_eq(client.read_some(), None)
    })
  })
}
