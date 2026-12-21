// MoonRoute infrastructure, no OSRM source.

///|
// The uncached reader assembles each peek or read from its starting bit.
// Use a separate source for counting so timed runs have no counters.
priv trait SampleSource {
  fn load_byte(Self, Int32) -> Int32
}

///|
impl SampleSource for BytesView with fn load_byte(self, index) {
  self[index].to_int()
}

///|
priv struct CountedBytes {
  data : BytesView
  mut accesses : Int32
}

///|
impl SampleSource for CountedBytes with fn load_byte(self, index) {
  self.accesses += 1
  self.data[index].to_int()
}

///|
priv struct UncachedReader[S] {
  source : S
  size : Int32
  mut position : Int32
}

///|
fn[S : SampleSource] UncachedReader::peek(
  self : UncachedReader[S],
  count : Int32,
) -> Int32 {
  let mut value = 0
  let mut shift = 0
  while shift < count {
    let position = self.position + shift
    let offset = position % 8
    let take = (count - shift).min(8 - offset)
    let byte = self.source.load_byte(position / 8)
    value = value | (((byte >> offset) & ((1 << take) - 1)) << shift)
    shift += take
  }
  value
}

///|
impl[S : SampleSource] DeflateInput for UncachedReader[S] with fn read_bits(
  self,
  count,
) {
  if count > self.size * 8 - self.position {
    raise InflateError("unexpected end of input")
  }
  let value = self.peek(count)
  self.position += count
  value
}

///|
impl[S : SampleSource] DeflateInput for UncachedReader[S] with fn lookup(
  self,
  tree,
) {
  let available = self.size * 8 - self.position
  let index = self.peek(available.min(9))
  let symbol = tree.lookup_symbols[index]
  let length = tree.lookup_lengths[index]
  if symbol < 0 || length > available {
    return -1
  }
  self.position += length
  symbol
}

///|
impl[S : SampleSource] DeflateInput for UncachedReader[S] with fn align(self) {
  self.position = (self.position + 7) / 8 * 8
}

///|
priv struct ReadCounts {
  mut accesses : Int32
  mut refills : Int32
  mut reads : Int32
  mut hits : Int32
  mut misses : Int32
}

///|
priv struct MeasuredReader {
  reader : BitReader
  counts : ReadCounts
}

///|
// Each lookup or read can load one pair or a final single byte.
fn MeasuredReader::record(self : MeasuredReader, before : Int32) -> Unit {
  let loaded = self.reader.next - before
  if loaded > 0 {
    self.counts.refills += 1
    self.counts.accesses += loaded
  }
}

///|
impl DeflateInput for MeasuredReader with fn read_bits(self, count) {
  let before = self.reader.next
  let value = self.reader.read_bits(count)
  self.record(before)
  self.counts.reads += 1
  value
}

///|
impl DeflateInput for MeasuredReader with fn lookup(self, tree) {
  let before = self.reader.next
  let symbol = self.reader.lookup(tree)
  self.record(before)
  if symbol >= 0 {
    self.counts.hits += 1
  } else {
    self.counts.misses += 1
  }
  symbol
}

///|
impl DeflateInput for MeasuredReader with fn align(self) {
  self.reader.align()
}

///|
priv struct ZlibSample {
  stream : BytesView
  size : Int32
}

///|
fn compare_readers(
  name : String,
  samples : Array[ZlibSample],
  baseline_accesses~ : Int32,
  cached_accesses~ : Int32,
  refills~ : Int32,
) -> Unit raise {
  let counts : ReadCounts = {
    accesses: 0,
    refills: 0,
    reads: 0,
    hits: 0,
    misses: 0,
  }
  let mut uncached = 0
  let mut bytes = 0
  let expected = samples.map(sample => {
    let result = zlib_decompress(sample.stream, max_output=sample.size)
    assert_eq(result.length(), sample.size)
    bytes += sample.size
    let data = sample.stream[2:]
    let source : CountedBytes = { data, accesses: 0, }
    let old : UncachedReader[_] = { source, size: data.length(), position: 0, }
    let cached : MeasuredReader = { reader: BitReader::new(data), counts, }
    assert_true(decode_blocks(old, Some(sample.size)) == result)
    assert_true(decode_blocks(cached, Some(sample.size)) == result)
    assert_eq((old.position + 7) / 8, data.length() - 4)
    assert_eq(cached.reader.consumed_bytes(), data.length() - 4)
    uncached += source.accesses
    result
  })
  assert_eq(uncached, baseline_accesses)
  assert_eq(counts.accesses, cached_accesses)
  assert_eq(counts.refills, refills)
  assert_true(counts.accesses < uncached)
  println(
    "\{name} output bytes \{bytes}, input byte accesses \{uncached} -> \{counts.accesses}, refills \{counts.refills}, reads \{counts.reads}, lookup hits \{counts.hits}, fallbacks \{counts.misses}",
  )

  // Alternate order. Keep the zlib trailer visible to both readers and
  // time the same block decoder. Check every result outside the timer.
  let baseline : Array[Double] = []
  let cached : Array[Double] = []
  let zlib : Array[Double] = []
  for round in 0..<5 {
    for turn in 0..<2 {
      let use_cache = (round + turn) % 2 == 0
      let start = @bench.monotonic_clock_start()
      let decoded = samples.map(sample => {
        let data = sample.stream[2:]
        if use_cache {
          decode_blocks(BitReader::new(data), Some(sample.size))
        } else {
          let old : UncachedReader[_] = {
            source: data,
            size: data.length(),
            position: 0,
          }
          decode_blocks(old, Some(sample.size))
        }
      })
      let ms = @bench.monotonic_clock_end(start) / 1000.0
      if use_cache {
        cached.push(ms)
      } else {
        baseline.push(ms)
      }
      assert_true(decoded == expected)
    }
    let start = @bench.monotonic_clock_start()
    let decoded = samples.map(sample => {
      zlib_decompress(sample.stream, max_output=sample.size)
    })
    zlib.push(@bench.monotonic_clock_end(start) / 1000.0)
    assert_true(decoded == expected)
  }
  baseline.sort()
  cached.sort()
  zlib.sort()
  println(
    "\{name} median of 5 in ms, uncached DEFLATE \{baseline[2]}, cached DEFLATE \{cached[2]}, full zlib \{zlib[2]}",
  )
}
