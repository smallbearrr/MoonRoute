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
  @async.with_timeout(5000, () => {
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
