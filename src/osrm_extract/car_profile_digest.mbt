// MoonRoute infrastructure, no OSRM source.

///|
let sha256_round_constants : FixedArray[UInt32] = [
  0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U, 0x3956c25bU, 0x59f111f1U, 0x923f82a4U,
  0xab1c5ed5U, 0xd807aa98U, 0x12835b01U, 0x243185beU, 0x550c7dc3U, 0x72be5d74U, 0x80deb1feU,
  0x9bdc06a7U, 0xc19bf174U, 0xe49b69c1U, 0xefbe4786U, 0x0fc19dc6U, 0x240ca1ccU, 0x2de92c6fU,
  0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU, 0x983e5152U, 0xa831c66dU, 0xb00327c8U, 0xbf597fc7U,
  0xc6e00bf3U, 0xd5a79147U, 0x06ca6351U, 0x14292967U, 0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU,
  0x53380d13U, 0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U, 0xa2bfe8a1U, 0xa81a664bU,
  0xc24b8b70U, 0xc76c51a3U, 0xd192e819U, 0xd6990624U, 0xf40e3585U, 0x106aa070U, 0x19a4c116U,
  0x1e376c08U, 0x2748774cU, 0x34b0bcb5U, 0x391c0cb3U, 0x4ed8aa4aU, 0x5b9cca4fU, 0x682e6ff3U,
  0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U, 0x90befffaU, 0xa4506cebU, 0xbef9a3f7U,
  0xc67178f2U,
]

///|
fn rotate_right(word : UInt32, count : Int32) -> UInt32 {
  (word >> count) | (word << (32 - count))
}

///|
// SHA-256 as specified in FIPS 180-4. Profile sources are bounded before hashing.
fn profile_source_sha256(source : BytesView) -> FixedArray[UInt32] {
  let digest : FixedArray[UInt32] = [
    0x6a09e667U, 0xbb67ae85U, 0x3c6ef372U, 0xa54ff53aU, 0x510e527fU, 0x9b05688cU,
    0x1f83d9abU, 0x5be0cd19U,
  ]
  let padded_size = (source.length() + 9 + 63) / 64 * 64
  let bit_length = source.length().to_uint64() * 8UL
  let words = FixedArray::make(64, 0U)
  for offset = 0; offset < padded_size; offset = offset + 64 {
    for i in 0..<16 {
      let mut word = 0U
      for j in 0..<4 {
        let position = offset + i * 4 + j
        let byte = if position < source.length() {
          source[position].to_uint()
        } else if position == source.length() {
          128U
        } else if position >= padded_size - 8 {
          (bit_length >> ((padded_size - 1 - position) * 8)).to_uint() & 255U
        } else {
          0U
        }
        word = (word << 8) | byte
      }
      words[i] = word
    }
    for i in 16..<64 {
      let x = words[i - 15]
      let y = words[i - 2]
      let low = rotate_right(x, 7) ^ rotate_right(x, 18) ^ (x >> 3)
      let high = rotate_right(y, 17) ^ rotate_right(y, 19) ^ (y >> 10)
      words[i] = words[i - 16] + low + words[i - 7] + high
    }
    let mut a = digest[0]
    let mut b = digest[1]
    let mut c = digest[2]
    let mut d = digest[3]
    let mut e = digest[4]
    let mut f = digest[5]
    let mut g = digest[6]
    let mut h = digest[7]
    for i in 0..<64 {
      let choice = (e & f) ^ (e.lnot() & g)
      let majority = (a & b) ^ (a & c) ^ (b & c)
      let upper = rotate_right(e, 6) ^ rotate_right(e, 11) ^ rotate_right(e, 25)
      let lower = rotate_right(a, 2) ^ rotate_right(a, 13) ^ rotate_right(a, 22)
      let first = h + upper + choice + sha256_round_constants[i] + words[i]
      let second = lower + majority
      h = g
      g = f
      f = e
      e = d + first
      d = c
      c = b
      b = a
      a = first + second
    }
    for i, word in [a, b, c, d, e, f, g, h] {
      digest[i] += word
    }
  }
  digest
}
