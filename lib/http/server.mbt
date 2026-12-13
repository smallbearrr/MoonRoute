// MoonRoute infrastructure, no OSRM source.

///|
pub struct Server {
  priv listener : @socket.TcpServer
  priv config : ServerConfig
  priv mut stopped : Bool
  priv mut started : Bool
  priv mut accepting : @async.Task[Unit]?
  priv clients : Map[Int32, ClientSession]
}

///|
priv struct ClientSession {
  reading : Ref[Bool]
  mut task : @async.Task[Unit]?
}

///|
pub async fn Server::start(config : ServerConfig) -> Server raise HttpError {
  guard config.port >= 0 && config.port <= 65535 else {
    raise HttpError("Invalid listening endpoint number: \{config.port}")
  }
  guard config.max_requests_per_connection > 0 else {
    raise HttpError("Maximum requests per connection must be positive")
  }
  let address = @socket.Addr::resolve(config.address, port=config.port) catch {
    error => raise HttpError("Cannot resolve \{config.address}: \{error}")
  }
  let listener = @socket.TcpServer::TcpServer(address, reuse_addr=true) catch {
    error => raise HttpError("Cannot listen on \{address}: \{error}")
  }
  {
    listener,
    config,
    stopped: false,
    started: false,
    accepting: None,
    clients: {},
  }
}

///|
pub fn Server::local_address(self : Server) -> String {
  self.listener.addr.to_string()
}

///|
/// Close the listener and interrupt waiting reads. Requests already in a
/// handler or writing a response are allowed to finish.
pub fn Server::stop(self : Server) -> Unit {
  guard !self.stopped else { return }
  self.stopped = true
  if self.accepting is Some(task) {
    task.cancel()
  }
  self.listener.close()
  // A client waiting for a complete request cannot delay shutdown.
  for _, client in self.clients {
    if client.reading.val && client.task is Some(task) {
      task.cancel()
    }
  }
}

///|
priv struct TcpStream {
  socket : @socket.Tcp
  peer : @socket.Addr
}

///|
impl Transport for TcpStream with fn read_some(self, max) {
  self.socket.read_some(max_len=max) catch {
    error => raise HttpError("Read failed: \{error}")
  }
}

///|
impl Transport for TcpStream with fn write_all(self, data) {
  self.socket.write(data) catch {
    error => raise HttpError("Write failed: \{error}")
  }
}

///|
impl Transport for TcpStream with fn shutdown_write(self) {
  self.socket.close()
}

///|
impl Transport for TcpStream with fn remote_address(self) {
  let endpoint = self.peer.to_string()
  let ipv6 = self.peer.is_ipv6()
  let separator = if ipv6 { "]:" } else { ":" }
  guard endpoint.split_once(separator) is Some((host, _)) else {
    abort("Invalid peer endpoint")
  }
  if ipv6 {
    host[1:].to_owned()
  } else {
    host.to_owned()
  }
}

///|
pub async fn Server::run(
  self : Server,
  handler : async (Request) -> Response,
) -> Unit {
  guard !self.stopped else { return }
  guard !self.started else { raise HttpError("Server is already running") }
  self.started = true
  defer self.stop()
  @async.with_task_group(group => {
    self.accepting = Some(
      group.spawn(() => {
        while !self.stopped {
          let (socket, peer) = self.listener.accept() catch {
            error => raise HttpError("Accept failed: \{error}")
          }
          if self.stopped {
            socket.close()
            break
          }
          let stream : TcpStream = { socket, peer, }
          let key = socket.fd()
          let client : ClientSession = { reading: Ref(true), task: None, }
          self.clients[key] = client
          client.task = Some(
            group.spawn(() => {
              defer self.clients.remove(key)
              serve_session(stream, self.config, handler, client.reading, () => {
                self.stopped
              })
            }),
          )
        }
      }),
    )
  })
}
