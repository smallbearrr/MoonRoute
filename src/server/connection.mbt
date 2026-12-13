// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/connection.hpp, src/server/connection.cpp

///|
const KEEPALIVE_MAX_REQUESTS = 512

///|
pub struct Connection {
  priv run : async () -> Unit
  priv mut started : Bool
}

///|
pub fn[T : @http.Transport] Connection::new(
  socket : T,
  handler : RequestHandler,
  max_header_size : Int32,
  max_body_size : UInt64,
  keepalive_timeout : Int32,
) -> Connection {
  let config = @http.ServerConfig::new(
    address="",
    port=0,
    max_header_size~,
    max_body_size~,
    keepalive_timeout~,
    max_requests_per_connection=KEEPALIVE_MAX_REQUESTS,
  )
  let run = async fn() {
    @http.serve_connection(
      socket,
      config,
      request => {
        let response = handler.handle_request(request)
        compress_response(request, response)
        response
      },
      keep_alive_at_limit=true,
      respond_http_1_1=true,
    )
  }
  { run, started: false, }
}

///|
/// Schedule the connection in the caller's task group and return immediately.
pub fn[A] Connection::start(
  self : Connection,
  group : @async.TaskGroup[A],
) -> Unit {
  guard !self.started else { return }
  group.spawn_bg(self.run)
  self.started = true
}

///|
fn determine_compression(request : Request) -> CompressionType {
  match request.headers.get("Accept-Encoding") {
    Some(value) if value.contains("gzip") => GzipRfc1952
    Some(value) if value.contains("deflate") => DeflateRfc1951
    _ => NoCompression
  }
}

///|
fn compress_response(request : Request, response : Response) -> Unit {
  guard !response.body.is_empty() else { return }
  let encoding = match determine_compression(request) {
    GzipRfc1952 => "gzip"
    DeflateRfc1951 => "deflate"
    NoCompression => return
  }
  response.body = @inflate.gzip_compress(response.body)
  response.headers.set("Content-Encoding", encoding)
  response.headers.set("Vary", "Accept-Encoding")
}
