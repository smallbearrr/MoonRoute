// MoonRoute infrastructure, no OSRM source.

///|
fn check_prefixes(
  bytes : Bytes,
  decode : (BytesView) -> Bytes raise @inflate.InflateError,
) -> Unit raise {
  for end in 0..<bytes.length() {
    assert_eq(
      capture_inflate_error(() => decode(bytes[:end]) |> ignore),
      "unexpected end of input",
    )
  }
}

///|
test "every proper prefix of a valid single stream is truncated" {
  for raw in [fixture_raw_dynamic, fixture_raw_fixed, fixture_raw_stored] {
    check_prefixes(raw, data => @inflate.inflate(data))
  }
  check_prefixes(fixture_zlib_stored, data => @inflate.zlib_decompress(data))
  check_prefixes(fixture_gzip_stored, data => @inflate.gzip_decompress(data))
  let plain = Bytes::makei(6000, i => (i % 60).to_byte())
  let sum = @inflate.adler32(1, plain[:])
  let wrapped = b"\x78\x9c" +
    fixture_raw_dynamic +
    Bytes::makei(4, i => (sum >> (24 - 8 * i)).to_byte())
  assert_eq(@inflate.zlib_decompress(wrapped[:]), plain)
  check_prefixes(wrapped, data => @inflate.zlib_decompress(data))
  check_prefixes(@inflate.gzip_compress(plain), data => {
    @inflate.gzip_decompress(data)
  })
}

///|
test "nonzero fixed padding and prefetched trailers end at the logical byte" {
  let raw = b"\xcb\x48\xcd\xc9\xc9\x07\xfc"
  let zlib = b"\x78\x01" + raw + b"\x06\x2c\x02\x15"
  let gzip_stream = fixture_gzip_stored[:10].to_owned() +
    raw +
    fixture_gzip_stored[20:].to_owned()
  assert_eq(@inflate.inflate(raw[:], max_output=0x7fffffff), b"hello")
  assert_eq(@inflate.zlib_decompress(zlib[:]), b"hello")
  assert_eq(
    @inflate.gzip_decompress((gzip_stream + gzip_stream)[:], max_output=10),
    b"hellohello",
  )
  for extra in [b"\x00", b"\xff\xff"] {
    assert_eq(
      capture_inflate_error(() => @inflate.inflate((raw + extra)[:]) |> ignore),
      "trailing data after end of stream",
    )
    assert_eq(
      capture_inflate_error(() => {
        @inflate.zlib_decompress((zlib + extra)[:]) |> ignore
      }),
      "trailing data after end of stream",
    )
  }
  let corrupt = gzip_stream[:17].to_owned() +
    b"\x87\xa6\x10\x36\x05\x00\x00\x00"
  assert_eq(
    capture_inflate_error(() => {
      @inflate.gzip_decompress((gzip_stream + corrupt)[:]) |> ignore
    }),
    "incorrect data check",
  )
}

///|
test "malformed codes keep precedence over output limits and trailing data" {
  for
    (bytes, message) in [
      (b"\x05\x00\x00\x00", "invalid code lengths set"),
      (b"\x1b\x03", "invalid literal/length code"),
      (b"\x03\x3e", "invalid distance code"),
      (b"\x03\x02", "invalid distance too far back"),
    ] {
    assert_eq(
      capture_inflate_error(() => {
        @inflate.inflate((bytes + b"\xff\xff")[:], max_output=0) |> ignore
      }),
      message,
    )
  }
  let truncated = fixture_raw_stored[:7]
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(truncated, max_output=2) |> ignore
    }),
    "output limit exceeded",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(truncated, max_output=3) |> ignore
    }),
    "unexpected end of input",
  )
}
