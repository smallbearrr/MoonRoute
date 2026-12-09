// MoonRoute infrastructure, no OSRM source.

///|
test "stored raw block decodes" {
  assert_eq(@inflate.inflate(fixture_raw_stored[:]), fixture_expected_hello)
  assert_eq(@inflate.inflate(b"\x01\x01\x00\xfe\xffa"[:]), b"a")
  assert_eq(@inflate.inflate(b"\x01\x00\x00\xff\xff"[:]), b"")
}

///|
test "fixed Huffman block decodes" {
  assert_eq(@inflate.inflate(fixture_raw_fixed[:]), fixture_expected_hello)
}

///|
test "compression level samples decode to identical bytes" {
  let level_zero = b"\x01\x05\x00\xfa\xffhello"
  let level_one = b"\xcb\x48\xcd\xc9\xc9\x07\x00"
  let level_six = b"\xcb\x48\xcd\xc9\xc9\x07\x00"
  let level_nine = b"\xcb\x48\xcd\xc9\xc9\x07\x00"
  assert_eq(@inflate.inflate(level_zero[:]), b"hello")
  assert_eq(@inflate.inflate(level_one[:]), b"hello")
  assert_eq(@inflate.inflate(level_six[:]), b"hello")
  assert_eq(@inflate.inflate(level_nine[:]), b"hello")
}

///|
test "dynamic Huffman block decodes repeated window data" {
  let expected = Bytes::makei(6000, i => (i % 60).to_byte())
  assert_eq(@inflate.inflate(fixture_raw_dynamic[:]), expected)
}

///|
test "dynamic block accepts an empty distance tree without matches" {
  assert_eq(
    @inflate.inflate(
      b"\x0d\xc0\x01\x09\x00\x00\x00\x80\xa0\xad\xfe\x3f\x21\x08"[:],
    ),
    b"a",
  )
}

///|
test "dynamic block rejects a match with an empty distance tree" {
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(
        b"\x0d\xc0\x01\x09\x00\x00\x00\x80\xa0\xff\xaf\x95\x00\x00"[:],
      )
      |> ignore
    }),
    "invalid distance code",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(
        b"\x0d\xc0\x01\x09\x00\x00\x00\x80\xa0\xff\xaf\x95\x00"[:],
      )
      |> ignore
    }),
    "invalid distance code",
  )
}

///|
test "zlib wrapper checks and decodes stored stream" {
  assert_eq(
    @inflate.zlib_decompress(fixture_zlib_stored[:]),
    fixture_expected_hello,
  )
}

///|
test "gzip wrapper checks and decodes fixed stream" {
  assert_eq(
    @inflate.gzip_decompress(fixture_gzip_stored[:]),
    fixture_expected_hello,
  )
}

///|
test "gzip members concatenate and enforce total output limit" {
  let one = b"\x1f\x8b\x08\x00\x00\x00\x00\x00\x04\x03\x01\x05\x00\xfa\xffhello\x86\xa6\x10\x36\x05\x00\x00\x00"
  assert_eq(@inflate.gzip_decompress((one + one)[:]), b"hellohello")
  let error = capture_inflate_error(() => {
    @inflate.gzip_decompress((one + one)[:], max_output=9) |> ignore
  })
  assert_eq(error, "output limit exceeded")
  assert_eq(
    capture_inflate_error(() => {
      @inflate.gzip_decompress((one + b"x")[:]) |> ignore
    }),
    "unexpected end of input",
  )
  assert_eq(
    capture_inflate_error(() => @inflate.gzip_decompress(b""[:]) |> ignore),
    "unexpected end of input",
  )
}

///|
test "gzip optional fields are parsed and header checksum is checked" {
  let filename = b"\x1f\x8b\x08\x08\x00\x00\x00\x00\x00\x03x\x00\xcb\x48\xcd\xc9\xc9\x07\x00\x86\xa6\x10\x36\x05\x00\x00\x00"
  let extra = b"\x1f\x8b\x08\x04\x00\x00\x00\x00\x00\x03\x01\x00\xaa\xcb\x48\xcd\xc9\xc9\x07\x00\x86\xa6\x10\x36\x05\x00\x00\x00"
  let comment = b"\x1f\x8b\x08\x10\x00\x00\x00\x00\x00\x03note\x00\xcb\x48\xcd\xc9\xc9\x07\x00\x86\xa6\x10\x36\x05\x00\x00\x00"
  let header_crc = b"\x1f\x8b\x08\x02\x00\x00\x00\x00\x00\x03\xa7\x77\xcb\x48\xcd\xc9\xc9\x07\x00\x86\xa6\x10\x36\x05\x00\x00\x00"
  assert_eq(@inflate.gzip_decompress(filename[:]), b"hello")
  assert_eq(@inflate.gzip_decompress(extra[:]), b"hello")
  assert_eq(@inflate.gzip_decompress(comment[:]), b"hello")
  assert_eq(@inflate.gzip_decompress(header_crc[:]), b"hello")
  let damaged_header_crc = b"\x1f\x8b\x08\x02\x00\x00\x00\x00\x00\x03\xa6\x77\xcb\x48\xcd\xc9\xc9\x07\x00\x86\xa6\x10\x36\x05\x00\x00\x00"
  assert_eq(
    capture_inflate_error(() => {
      @inflate.gzip_decompress(damaged_header_crc[:]) |> ignore
    }),
    "header crc mismatch",
  )
}

///|
test "raw and zlib streams reject trailing bytes" {
  let raw = b"\x01\x05\x00\xfa\xffhello"
  assert_eq(
    capture_inflate_error(() => @inflate.inflate((raw + b"x")[:]) |> ignore),
    "trailing data after end of stream",
  )
  let wrapped = b"\x78\x01\x01\x05\x00\xfa\xffhello\x06\x2c\x02\x15x"
  assert_eq(
    capture_inflate_error(() => @inflate.zlib_decompress(wrapped[:]) |> ignore),
    "trailing data after end of stream",
  )
}

///|
test "basic malformed blocks and output boundary report errors" {
  assert_eq(
    capture_inflate_error(() => @inflate.inflate(b"\x07"[:]) |> ignore),
    "invalid block type",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(b"\x01\x01\x00\x00\x00"[:]) |> ignore
    }),
    "invalid stored block lengths",
  )
  assert_eq(
    capture_inflate_error(() => @inflate.inflate(b""[:]) |> ignore),
    "unexpected end of input",
  )
  let raw = b"\x01\x05\x00\xfa\xffhello"
  assert_eq(
    capture_inflate_error(() => @inflate.inflate(raw[:], max_output=4) |> ignore),
    "output limit exceeded",
  )
  assert_eq(@inflate.inflate(raw[:], max_output=5), b"hello")
}

///|
test "zlib and gzip wrappers report header and trailer errors" {
  assert_eq(
    capture_inflate_error(() => {
      @inflate.zlib_decompress(b"\x79\x00"[:]) |> ignore
    }),
    "unknown compression method",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.zlib_decompress(b"\x88\x00"[:]) |> ignore
    }),
    "invalid window size",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.zlib_decompress(b"\x78\x00"[:]) |> ignore
    }),
    "incorrect header check",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.zlib_decompress(b"\x78\x20"[:]) |> ignore
    }),
    "preset dictionary not supported",
  )
  let bad_adler = b"\x78\x01\x01\x05\x00\xfa\xffhello\x06\x2c\x02\x14"
  assert_eq(
    capture_inflate_error(() => @inflate.zlib_decompress(bad_adler[:]) |> ignore),
    "incorrect data check",
  )
  let bad_flags = b"\x1f\x8b\x08\xe0\x00\x00\x00\x00\x00\x03\x00\x00\x00\x00\x00\x00\x00\x00"
  assert_eq(
    capture_inflate_error(() => @inflate.gzip_decompress(bad_flags[:]) |> ignore),
    "unknown header flags set",
  )
  let bad_crc = b"\x1f\x8b\x08\x00\x00\x00\x00\x00\x04\x03\x01\x05\x00\xfa\xffhello\x87\xa6\x10\x36\x05\x00\x00\x00"
  assert_eq(
    capture_inflate_error(() => @inflate.gzip_decompress(bad_crc[:]) |> ignore),
    "incorrect data check",
  )
  let bad_size = b"\x1f\x8b\x08\x00\x00\x00\x00\x00\x04\x03\x01\x05\x00\xfa\xffhello\x86\xa6\x10\x36\x06\x00\x00\x00"
  assert_eq(
    capture_inflate_error(() => @inflate.gzip_decompress(bad_size[:]) |> ignore),
    "incorrect length check",
  )
}

///|
test "reserved Huffman symbols and premature distances are rejected" {
  assert_eq(
    capture_inflate_error(() => @inflate.inflate(b"\x1b\x03"[:]) |> ignore),
    "invalid literal/length code",
  )
  assert_eq(
    capture_inflate_error(() => @inflate.inflate(b"\x03\x3e"[:]) |> ignore),
    "invalid distance code",
  )
  assert_eq(
    capture_inflate_error(() => @inflate.inflate(b"\x03\x02"[:]) |> ignore),
    "invalid distance too far back",
  )
}

///|
test "malformed dynamic Huffman trees report their error categories" {
  assert_eq(
    capture_inflate_error(() => @inflate.inflate(b"\xfd\x00\x00"[:]) |> ignore),
    "too many length or distance symbols",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(b"\x05\x00\x00\x00"[:]) |> ignore
    }),
    "invalid code lengths set",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(b"\x05\x00\x24\x49\x00"[:]) |> ignore
    }),
    "invalid bit length repeat",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(b"\x05\x00\x80\xe4\x7f\x1b"[:]) |> ignore
    }),
    "invalid literal/lengths set",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(b"\x05\xc0\x01\x09\x00\x00\x00\x80\xa0\xff\xaf\x13"[:])
      |> ignore
    }),
    "invalid literal/lengths set",
  )
  assert_eq(
    capture_inflate_error(() => {
      @inflate.inflate(
        b"\x05\xc2\x87\x05\x00\x00\x00\x00\xa0\xff\xbf\x6e\x00"[:],
      )
      |> ignore
    }),
    "invalid distances set",
  )
}

///|
test "large stored blocks preserve deterministic binary input" {
  let expected = Bytes::makei(70_000, i => ((i * 73 + i / 13) & 255).to_byte())
  let compressed = stored_deflate(expected[:])
  assert_eq(@inflate.inflate(compressed[:]), expected)
}

///|
test "stored stream preserves deterministic pseudo-random bytes" {
  let expected = Bytes::makei(4096, i => {
    let value = i.to_int64() * 6364136223846793005L + 1442695040888963407L
    ((value >> 32) & 255L).to_int().to_byte()
  })
  let compressed = stored_deflate(expected[:])
  assert_eq(@inflate.inflate(compressed[:]), expected)
}

///|
test "fixed block copies from the far end of the deflate window" {
  let first_window = Bytes::makei(32768, i => {
    let value = i.to_int64() * 6364136223846793005L + 1442695040888963407L
    ((value >> 32) & 255L).to_int().to_byte()
  })
  let compressed : Array[Byte] = []
  compressed.push((0).to_byte())
  compressed.push((0).to_byte())
  compressed.push((128).to_byte())
  compressed.push((255).to_byte())
  compressed.push((127).to_byte())
  for byte in first_window {
    compressed.push(byte)
  }
  for byte in b"\x1b\xbd\xff\x1f\x00" {
    compressed.push(byte)
  }
  let expected = Bytes::makei(33026, i => {
    first_window[if i < 32768 { i } else { i - 32768 }]
  })
  assert_eq(@inflate.inflate(Bytes::from_array(compressed)[:]), expected)
}

///|
fn stored_deflate(input : BytesView) -> Bytes {
  let output : Array[Byte] = []
  let mut offset = 0
  if input.length() == 0 {
    output.push((1).to_byte())
    output.push((0).to_byte())
    output.push((0).to_byte())
    output.push((255).to_byte())
    output.push((255).to_byte())
  }
  while offset < input.length() {
    let remaining = input.length() - offset
    let length = if remaining > 65535 { 65535 } else { remaining }
    let final_block = offset + length == input.length()
    output.push(if final_block { (1).to_byte() } else { (0).to_byte() })
    output.push((length & 255).to_byte())
    output.push((length >> 8).to_byte())
    let inverse = length ^ 0xFFFF
    output.push((inverse & 255).to_byte())
    output.push((inverse >> 8).to_byte())
    for index in offset..<(offset + length) {
      output.push(input[index])
    }
    offset += length
  }
  Bytes::from_array(output)
}

///|
fn capture_inflate_error(
  action : () -> Unit raise @inflate.InflateError,
) -> String {
  try {
    action()
    "no error"
  } catch {
    @inflate.InflateError::InflateError(message) => message
  }
}
