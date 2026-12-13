// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/server.hpp

///|
pub struct Server {
  priv listener : @http.Server
  priv request_handler : RequestHandler
  priv thread_pool_size : UInt32
  priv config : @http.ServerConfig
}

///|
pub async fn Server::create_server(
  ip_address : String,
  ip_port : Int32,
  requested_num_threads : UInt32,
  keepalive_timeout : Int16,
  max_header_size : UInt32,
  max_body_size : UInt64,
) -> Server raise @base.Exception {
  @base.Log::new(LogInfo).write("HTTP/1.1 server").flush()
  let hardware_threads = @platform.hardware_concurrency().max(1U)
  Server::new(
    ip_address,
    ip_port,
    hardware_threads.min(requested_num_threads),
    keepalive_timeout,
    max_header_size,
    max_body_size,
  )
}

///|
pub async fn Server::new(
  address : String,
  port : Int32,
  thread_pool_size : UInt32,
  keepalive_timeout : Int16,
  max_header_size : UInt32,
  max_body_size : UInt64,
) -> Server raise @base.Exception {
  let config = @http.ServerConfig::new(
    address~,
    port~,
    keepalive_timeout=keepalive_timeout.to_int(),
    max_header_size=max_header_size.min(2147483647U).reinterpret_as_int(),
    max_body_size~,
  )
  let listener = @http.Server::start_with_port_reuse(config, reuse_port=true) catch {
    @http.HttpError(message) => raise @base.exception(message)
  }
  @base.Log::new(LogInfo)
  .write("Listening on: \{listener.local_address()}")
  .flush()
  {
    listener,
    request_handler: RequestHandler::new(),
    thread_pool_size,
    config,
  }
}

///|
pub async fn Server::run(self : Server) -> Unit raise @base.Exception {
  if self.thread_pool_size == 0U {
    return
  }
  self.listener.serve_transports(
    on_accept_error=message => {
      @base.Log::new(LogError).write("Accept error: \{message}").flush()
    },
    stream => {
      @async.with_task_group(group => {
        Connection::new(
          stream,
          self.request_handler,
          self.config.max_header_size,
          self.config.max_body_size,
          self.config.keepalive_timeout,
        ).start(group)
      })
    },
  ) catch {
    error => raise @base.exception(error.to_string())
  }
}

///|
pub fn Server::stop(self : Server) -> Unit {
  self.listener.stop()
}

///|
pub fn Server::register_service_handler(
  self : Server,
  service_handler : &ServiceHandlerInterface?,
) -> Unit {
  self.request_handler.register_service_handler(service_handler)
}

///|
pub fn Server::local_address(self : Server) -> String {
  self.listener.local_address()
}
