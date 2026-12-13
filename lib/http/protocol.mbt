// MoonRoute infrastructure, no OSRM source.

///|
fn is_token_byte(byte : Byte) -> Bool {
  match byte {
    b'0'..<=b'9'
    | b'A'..<=b'Z'
    | b'a'..<=b'z'
    | b'!'
    | b'#'
    | b'$'
    | b'%'
    | b'&'
    | b'\''
    | b'*'
    | b'+'
    | b'-'
    | b'.'
    | b'^'
    | b'_'
    | b'`'
    | b'|'
    | b'~' => true
    _ => false
  }
}

///|
fn is_field_byte(byte : Byte) -> Bool {
  byte == b'\t' || (byte >= b' ' && byte != b'\x7f')
}

///|
fn is_ows(byte : Byte) -> Bool {
  byte == b' ' || byte == b'\t'
}

///|
fn wire_text(bytes : BytesView) -> String {
  @utf8.decode(bytes, ignore_bom=true) catch {
    // Field values can include opaque bytes. Preserve them as code points.
    _ => String::from_iter(bytes.iter().map(byte => byte.to_char()))
  }
}

///|
fn parse_request_line(
  line : BytesView,
) -> (Method, String, Int32) raise HttpError {
  guard line.find(b" ") is Some(method_end) && method_end > 0 else {
    raise HttpError("Invalid request line")
  }
  let after_method = line[method_end + 1:]
  guard after_method.find(b" ") is Some(target_end) && target_end > 0 else {
    raise HttpError("Invalid request line")
  }
  let method_bytes = line[:method_end]
  let target = after_method[:target_end]
  for byte in method_bytes {
    guard is_token_byte(byte) else { raise HttpError("Invalid method") }
  }
  for byte in target {
    guard byte > b' ' && byte != b'\x7f' else {
      raise HttpError("Invalid request target")
    }
  }
  let minor = match after_method[target_end + 1:] {
    b"HTTP/1.0" => 0
    b"HTTP/1.1" => 1
    _ => raise HttpError("Invalid HTTP version")
  }
  let verb = match wire_text(method_bytes) {
    "GET" => Method::Get
    "HEAD" => Method::Head
    "POST" => Method::Post
    "OPTIONS" => Method::Options
    "PUT" => Method::Put
    "DELETE" => Method::Delete
    "PATCH" => Method::Patch
    name => Method::Other(name)
  }
  (verb, wire_text(target), minor)
}

///|
fn parse_header(line : BytesView) -> (String, String) raise HttpError {
  guard line.find(b":") is Some(colon) && colon > 0 else {
    raise HttpError("Invalid header field")
  }
  let name = line[:colon]
  for byte in name {
    guard is_token_byte(byte) else { raise HttpError("Invalid header name") }
  }
  let value = line[colon + 1:]
  for byte in value {
    guard is_field_byte(byte) else { raise HttpError("Invalid header value") }
  }
  (wire_text(name), wire_text(value).trim(chars=" \t").to_owned())
}

///|
fn parse_content_length(text : StringView) -> UInt64 raise HttpError {
  let digits = text.trim(chars=" \t")
  guard !digits.is_empty() else { raise HttpError("Invalid Content-Length") }
  let mut length : UInt64 = 0
  for digit in digits {
    guard digit >= '0' && digit <= '9' else {
      raise HttpError("Invalid Content-Length")
    }
    let value = (digit.to_int() - 48).to_uint64()
    guard length <= (@uint64.MAX_VALUE - value) / 10 else {
      raise HttpError("Content-Length overflow")
    }
    length = length * 10 + value
  }
  length
}

///|
fn request_framing(headers : Headers) -> (Bool, UInt64) raise HttpError {
  let mut length = None
  let mut chunked = false
  for (name, value) in headers.iter() {
    if name.equal_ignore_ascii_case("Content-Length") {
      for item in value.split(",") {
        let next = parse_content_length(item)
        if length is Some(previous) && previous != next {
          raise HttpError("Conflicting Content-Length values")
        }
        length = Some(next)
      }
    } else if name.equal_ignore_ascii_case("Transfer-Encoding") {
      for item in value.split(",") {
        let coding = item.trim(chars=" \t").to_owned()
        guard !chunked && !coding.is_empty() else {
          raise HttpError("Invalid Transfer-Encoding")
        }
        chunked = coding.equal_ignore_ascii_case("chunked")
      }
    }
  }
  (chunked, length.unwrap_or(0))
}

///|
fn request_keeps_alive(request : Request) -> Bool {
  let mut keep = request.version_minor == 1
  for (name, value) in request.headers.iter() {
    if name.equal_ignore_ascii_case("Connection") {
      for item in value.split(",") {
        let token = item.trim(chars=" \t").to_owned()
        if token.equal_ignore_ascii_case("close") {
          return false
        }
        if token.equal_ignore_ascii_case("keep-alive") {
          keep = true
        }
      }
    }
  }
  keep
}

///|
fn write_header(
  out : StringBuilder,
  name : String,
  value : String,
) -> Unit raise HttpError {
  let name_bytes = @utf8.encode(name)
  guard !name_bytes.is_empty() else {
    raise HttpError("Invalid response header name")
  }
  for byte in name_bytes {
    guard is_token_byte(byte) else {
      raise HttpError("Invalid response header name")
    }
  }
  for byte in @utf8.encode(value) {
    guard is_field_byte(byte) else {
      raise HttpError("Invalid response header value")
    }
  }
  out.write_string("\{name}: \{value}\r\n")
}

///|
async fn[T : Transport] write_response(
  transport : T,
  request : Request,
  response : Response,
  keep : Bool,
  timeout_seconds : Int32,
  remaining : Int32,
  version_minor~ : Int32,
  preserve_connection_headers~ : Bool,
) -> Unit {
  let has_payload = response.status != 204 &&
    (response.status < 100 || response.status >= 200)
  let status = response.status
  let out = StringBuilder()
  out.write_string(
    "HTTP/1.\{version_minor} \{status} \{reason_phrase(status)}\r\n",
  )
  for (name, value) in response.headers.iter() {
    // This writer owns message framing and only emits an unchunked body.
    if !name.equal_ignore_ascii_case("Content-Length") &&
      (
        preserve_connection_headers ||
        (
          !name.equal_ignore_ascii_case("Connection") &&
          !name.equal_ignore_ascii_case("Keep-Alive")
        )
      ) &&
      !name.equal_ignore_ascii_case("Transfer-Encoding") {
      write_header(out, name, value)
    }
  }
  if !preserve_connection_headers || response.headers.get("Connection") is None {
    let value = if keep { "keep-alive" } else { "close" }
    out.write_string("Connection: \{value}\r\n")
  }
  if keep &&
    (!preserve_connection_headers || response.headers.get("Keep-Alive") is None) {
    out.write_string(
      "Keep-Alive: timeout=\{timeout_seconds}, max=\{remaining}\r\n",
    )
  }
  if has_payload {
    out.write_string("Content-Length: \{response.body.length()}\r\n")
  }
  out.write_string("\r\n")
  // Capture the body before yielding so its length matches the serialized header.
  let body = response.body
  transport.write_all(@utf8.encode(out.to_string())[:])
  if has_payload && !(request.method is Head) && !body.is_empty() {
    transport.write_all(body[:])
  }
}
