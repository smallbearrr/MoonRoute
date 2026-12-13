// MoonRoute infrastructure, no OSRM source.

///|
priv struct RequestReader[T] {
  stream : T
  mut pending : BytesView
}

///|
async fn[T : Transport] RequestReader::refill(self : RequestReader[T]) -> Bool {
  match self.stream.read_some(8192) {
    Some(bytes) if !bytes.is_empty() => {
      self.pending = bytes[:]
      true
    }
    _ => false
  }
}

///|
async fn[T : Transport] RequestReader::read_byte(
  self : RequestReader[T],
) -> Byte {
  if self.pending.is_empty() && !self.refill() {
    raise HttpError("Incomplete request")
  }
  let byte = self.pending[0]
  self.pending = self.pending[1:]
  byte
}

///|
async fn[T : Transport] RequestReader::read_header_line(
  self : RequestReader[T],
  budget : Int32,
) -> Bytes {
  let line = @buffer.Buffer()
  for ;; {
    guard line.length() + 2 <= budget else {
      raise HttpError("Request headers exceed size limit")
    }
    let byte = self.read_byte()
    if byte == b'\r' {
      guard self.read_byte() == b'\n' else {
        raise HttpError("Invalid line ending")
      }
      return line.to_bytes()
    }
    guard byte != b'\n' else { raise HttpError("Invalid line ending") }
    line.write_byte(byte)
  }
}

///|
async fn[T : Transport] RequestReader::append_body(
  self : RequestReader[T],
  body : @buffer.Buffer,
  length : Int32,
) -> Unit {
  for remaining = length; remaining > 0; {
    if self.pending.is_empty() && !self.refill() {
      raise HttpError("Incomplete request body")
    }
    let count = remaining.min(self.pending.length())
    body.write_bytesview(self.pending[:count])
    self.pending = self.pending[count:]
    continue remaining - count
  }
}

///|
fn hex_digit(byte : Byte) -> Int32 {
  match byte {
    b'0'..<=b'9' => byte.to_int() - 48
    b'a'..<=b'f' => byte.to_int() - 87
    b'A'..<=b'F' => byte.to_int() - 55
    _ => -1
  }
}

///|
async fn[T : Transport] RequestReader::skip_ows(
  self : RequestReader[T],
  first : Byte,
) -> Byte {
  let mut byte = first
  while is_ows(byte) {
    byte = self.read_byte()
  }
  byte
}

///|
async fn[T : Transport] RequestReader::skip_token(
  self : RequestReader[T],
  first : Byte,
) -> Byte {
  guard is_token_byte(first) else { raise HttpError("Expected token") }
  let mut byte = self.read_byte()
  while is_token_byte(byte) {
    byte = self.read_byte()
  }
  byte
}

///|
async fn[T : Transport] RequestReader::skip_quoted(
  self : RequestReader[T],
) -> Byte {
  for ;; {
    match self.read_byte() {
      b'"' => return self.read_byte()
      b'\\' => {
        guard is_field_byte(self.read_byte()) else {
          raise HttpError("Invalid quoted chunk extension")
        }
      }
      byte if is_field_byte(byte) => ()
      _ => raise HttpError("Invalid quoted chunk extension")
    }
  }
}

///|
async fn[T : Transport] RequestReader::skip_chunk_extensions(
  self : RequestReader[T],
  first : Byte,
) -> Unit {
  let mut byte = first
  while byte != b'\r' {
    guard self.skip_ows(byte) == b';' else {
      raise HttpError("Invalid chunk extension")
    }
    let name = self.skip_ows(self.read_byte())
    byte = self.skip_ows(self.skip_token(name))
    if byte == b'=' {
      let value = self.skip_ows(self.read_byte())
      byte = if value == b'"' {
        self.skip_quoted()
      } else {
        self.skip_token(value)
      }
    }
  }
}

///|
async fn[T : Transport] RequestReader::read_chunk_size(
  self : RequestReader[T],
  budget : UInt64,
) -> UInt64 {
  let mut byte = self.read_byte()
  guard hex_digit(byte) >= 0 else { raise HttpError("Invalid chunk size") }
  let mut length : UInt64 = 0
  while hex_digit(byte) >= 0 {
    let value = hex_digit(byte).to_uint64()
    guard value <= budget && length <= (budget - value) / 16 else {
      raise HttpError("Request body exceeds size limit")
    }
    length = length * 16 + value
    byte = self.read_byte()
  }
  self.skip_chunk_extensions(byte)
  guard self.read_byte() == b'\n' else {
    raise HttpError("Invalid chunk line ending")
  }
  length
}

///|
async fn[T : Transport] RequestReader::skip_trailers(
  self : RequestReader[T],
) -> Unit {
  for ;; {
    let mut byte = self.read_byte()
    if byte == b'\r' {
      guard self.read_byte() == b'\n' else {
        raise HttpError("Invalid trailer ending")
      }
      return
    }
    guard self.skip_token(byte) == b':' else {
      raise HttpError("Invalid trailer name")
    }
    byte = self.read_byte()
    while is_field_byte(byte) {
      byte = self.read_byte()
    }
    guard byte == b'\r' && self.read_byte() == b'\n' else {
      raise HttpError("Invalid trailer ending")
    }
  }
}

///|
async fn[T : Transport] RequestReader::read_body(
  self : RequestReader[T],
  chunked : Bool,
  length : UInt64,
  max_size : UInt64,
) -> Bytes {
  let body = @buffer.Buffer()
  // Bytes and its builder use signed indices.
  let limit = max_size.min(@int.MAX_VALUE.to_uint64())
  if chunked {
    for ;; {
      let size = self.read_chunk_size(limit - body.length().to_uint64())
      if size == 0 {
        self.skip_trailers()
        break
      }
      self.append_body(body, size.to_int())
      guard self.read_byte() == b'\r' && self.read_byte() == b'\n' else {
        raise HttpError("Invalid chunk ending")
      }
    }
  } else {
    guard length <= limit else {
      raise HttpError("Request body exceeds size limit")
    }
    self.append_body(body, length.to_int())
  }
  body.to_bytes()
}

///|
async fn[T : Transport] RequestReader::read_request(
  self : RequestReader[T],
  config : ServerConfig,
) -> Request? {
  if self.pending.is_empty() && !self.refill() {
    return None
  }
  let line = self.read_header_line(config.max_header_size)
  let (verb, target, version_minor) = parse_request_line(line[:])
  let headers = Headers::new()
  for left = config.max_header_size - line.length() - 2 {
    let line = self.read_header_line(left)
    if line.is_empty() {
      break
    }
    headers.entries.push(parse_header(line[:]))
    continue left - line.length() - 2
  }
  let (chunked, length) = request_framing(headers)
  let body = self.read_body(chunked, length, config.max_body_size)
  Some({
    method: verb,
    target,
    version_minor,
    headers,
    body,
    remote_address: self.stream.remote_address(),
  })
}

///|
async fn[A] with_io_timeout(seconds : Int32, operation : async () -> A) -> A {
  if seconds <= 0 {
    return operation()
  }
  let duration = seconds.to_int64() * 1000
  let timer_limit = @int.MAX_VALUE.to_int64()
  if duration <= timer_limit {
    return @async.with_timeout(duration.to_int(), operation)
  }
  @async.with_task_group(group => {
    group.spawn_bg(no_wait=true, () => {
      for remaining = duration; remaining > 0; {
        let interval = remaining.min(timer_limit)
        @async.sleep(interval.to_int())
        continue remaining - interval
      }
      raise HttpError("Connection timed out")
    })
    operation()
  })
}

///|
pub async fn[T : Transport] serve_connection(
  stream : T,
  config : ServerConfig,
  handler : async (Request) -> Response,
  keep_alive_at_limit~ : Bool = false,
  respond_http_1_1~ : Bool = false,
) -> Unit noraise {
  serve_session(
    stream,
    config,
    handler,
    Ref(false),
    () => false,
    keep_alive_at_limit~,
    respond_http_1_1~,
  )
}

///|
async fn[T : Transport] serve_session(
  stream : T,
  config : ServerConfig,
  handler : async (Request) -> Response,
  reading : Ref[Bool],
  stopping : () -> Bool,
  keep_alive_at_limit~ : Bool = false,
  respond_http_1_1~ : Bool = false,
) -> Unit noraise {
  defer stream.shutdown_write()
  let reader : RequestReader[T] = { stream, pending: b""[:], }
  let limit = config.max_requests_per_connection
  for count in 0..<limit {
    if stopping() {
      break
    }
    reading.val = true
    let request = with_io_timeout(config.keepalive_timeout, () => {
      reader.read_request(config)
    }) catch {
      _ => break
    }
    reading.val = false
    guard request is Some(request) else { break }
    let wants_keep_alive = request_keeps_alive(request)
    let response = handler(request) catch { _ => internal_error_response() }
    let keep = wants_keep_alive && !stopping()
    let read_next = keep && count + 1 < limit
    with_io_timeout(config.keepalive_timeout, () => {
      write_response(
        stream,
        request,
        response,
        if keep_alive_at_limit {
          keep
        } else {
          read_next
        },
        config.keepalive_timeout,
        limit - count,
        version_minor=if respond_http_1_1 { 1 } else { request.version_minor },
        preserve_connection_headers=keep_alive_at_limit,
      )
    }) catch {
      _ => break
    }
    if !read_next {
      break
    }
  }
}
