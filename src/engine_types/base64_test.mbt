// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/base64.cpp

///|
test "base64 decoders reject invalid characters" {
  for invalid in ["Invalid!", "Zm9v!"] {
    try @engine_types.decode_base64(invalid) catch {
      @base.Exception(_) => ()
    } noraise {
      _ => fail("expected an invalid base64 character error")
    }
    try {
      let decoded : Array[Byte] = @engine_types.decode_base64_bytewise(invalid)
      decoded
    } catch {
      @base.Exception(_) => ()
    } noraise {
      _ => fail("expected an invalid base64 character error")
    }
  }
}
