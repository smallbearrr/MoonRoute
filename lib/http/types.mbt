// MoonRoute infrastructure, no OSRM source.

///|
pub(all) enum Method {
  Get
  Head
  Post
  Options
  Put
  Delete
  Patch
  Other(String)
}

///|
pub fn Method::to_string(self : Method) -> String {
  match self {
    Get => "GET"
    Head => "HEAD"
    Post => "POST"
    Options => "OPTIONS"
    Put => "PUT"
    Delete => "DELETE"
    Patch => "PATCH"
    Other(name) => name
  }
}

///|
pub struct Headers {
  priv entries : Array[(String, String)]
}

///|
pub fn Headers::new() -> Headers {
  { entries: [], }
}

///|
pub fn Headers::get(self : Headers, name : String) -> String? {
  for pair in self.entries {
    if pair.0.equal_ignore_ascii_case(name) {
      return Some(pair.1)
    }
  }
  None
}

///|
pub fn Headers::set(self : Headers, name : String, value : String) -> Unit {
  let mut replaced = false
  self.entries.retain_map(pair => {
    if !pair.0.equal_ignore_ascii_case(name) {
      Some(pair)
    } else if replaced {
      None
    } else {
      replaced = true
      Some((pair.0, value))
    }
  })
  if !replaced {
    self.entries.push((name, value))
  }
}

///|
pub fn Headers::remove(self : Headers, name : String) -> Unit {
  self.entries.retain(pair => !pair.0.equal_ignore_ascii_case(name))
}

///|
pub fn Headers::iter(self : Headers) -> Iter[(String, String)] {
  self.entries.iter()
}

///|
pub(all) struct Request {
  method : Method
  target : String
  version_minor : Int32
  headers : Headers
  body : Bytes
  remote_address : String
}

///|
pub(all) struct Response {
  mut status : Int32
  headers : Headers
  mut body : Bytes
}

///|
pub fn Response::new(status~ : Int32 = 200) -> Response {
  { status, headers: Headers::new(), body: b"", }
}

///|
pub fn reason_phrase(status : Int32) -> String {
  match status {
    100 => "Continue"
    101 => "Switching Protocols"
    102 => "Processing"
    103 => "Early Hints"
    200 => "OK"
    201 => "Created"
    202 => "Accepted"
    203 => "Non-Authoritative Information"
    204 => "No Content"
    205 => "Reset Content"
    206 => "Partial Content"
    207 => "Multi-Status"
    208 => "Already Reported"
    226 => "IM Used"
    300 => "Multiple Choices"
    301 => "Moved Permanently"
    302 => "Found"
    303 => "See Other"
    304 => "Not Modified"
    305 => "Use Proxy"
    307 => "Temporary Redirect"
    308 => "Permanent Redirect"
    400 => "Bad Request"
    401 => "Unauthorized"
    402 => "Payment Required"
    403 => "Forbidden"
    404 => "Not Found"
    405 => "Method Not Allowed"
    406 => "Not Acceptable"
    407 => "Proxy Authentication Required"
    408 => "Request Timeout"
    409 => "Conflict"
    410 => "Gone"
    411 => "Length Required"
    412 => "Precondition Failed"
    413 => "Payload Too Large"
    414 => "URI Too Long"
    415 => "Unsupported Media Type"
    416 => "Range Not Satisfiable"
    417 => "Expectation Failed"
    418 => "I'm a Teapot"
    421 => "Misdirected Request"
    422 => "Unprocessable Content"
    423 => "Locked"
    424 => "Failed Dependency"
    425 => "Too Early"
    426 => "Upgrade Required"
    428 => "Precondition Required"
    429 => "Too Many Requests"
    431 => "Request Header Fields Too Large"
    451 => "Unavailable For Legal Reasons"
    500 => "Internal Server Error"
    501 => "Not Implemented"
    502 => "Bad Gateway"
    503 => "Service Unavailable"
    504 => "Gateway Timeout"
    505 => "HTTP Version Not Supported"
    506 => "Variant Also Negotiates"
    507 => "Insufficient Storage"
    508 => "Loop Detected"
    510 => "Not Extended"
    511 => "Network Authentication Required"
    _ => ""
  }
}

///|
pub fn internal_error_response() -> Response {
  let response = Response::new(status=500)
  response.headers.set("Content-Type", "application/json; charset=UTF-8")
  response.body = b"{\"code\": \"InternalError\",\"message\":\"Internal Server Error\"}"
  response
}

///|
pub(all) struct ServerConfig {
  address : String
  port : Int32
  keepalive_timeout : Int32
  max_header_size : Int32
  max_body_size : UInt64
  max_requests_per_connection : Int32
}

///|
pub fn ServerConfig::new(
  address~ : String,
  port~ : Int32,
  keepalive_timeout~ : Int32,
  max_header_size~ : Int32,
  max_body_size~ : UInt64,
  max_requests_per_connection~ : Int32 = 512,
) -> ServerConfig {
  {
    address,
    port,
    keepalive_timeout,
    max_header_size,
    max_body_size,
    max_requests_per_connection,
  }
}

///|
pub suberror HttpError {
  HttpError(String)
}

///|
/// Read at most the requested number of bytes, returning None at EOF.
/// Writes complete only when all bytes have been sent. The connection loop
/// enforces deadlines by cancelling the pending operation.
pub(open) trait Transport {
  async fn read_some(Self, max : Int32) -> Bytes? raise HttpError
  async fn write_all(Self, data : BytesView) -> Unit raise HttpError
  fn shutdown_write(Self) -> Unit
  fn remote_address(Self) -> String
}
