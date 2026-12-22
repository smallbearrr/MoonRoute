// MoonRoute infrastructure, no OSRM source.

///|
test "production tag and numeric comparison benchmark" {
  let context = LuaScriptingContext::new(
    @profile_api.LocationDependentData::new([]),
    @extractor_main.DrivingSideIndex::new(Off),
  )
  let buffer = @osmium.Buffer::new()
  ignore(buffer.add_way(id=1L, nodes=[], tags=[("highway", "residential")]))
  let binding = context.get_objects().way
  let way = buffer.ways()[0]
  let runner = context.state.load(
    b"local way,n=...; local hits=0; for i=1,n do local road=way:get_value_by_key('highway'); local missing=way:get_value_by_key('surface','paved'); if road and missing and i>=1.0 and i<=n then hits=hits+1 end end; return hits",
    "tag benchmark",
  )
  for count in [10000L, 50000L, 150000L] {
    let args = [binding.wrap_lazy(way), @lua.Value::int(count)]
    let samples = []
    for _ in 0..<5 {
      let start = @bench.monotonic_clock_start()
      let result = context.state.call(runner, args)
      samples.push(@bench.monotonic_clock_end(start) / 1000.0)
      assert_eq(result[0].as_int(), Some(count))
    }
    samples.sort()
    println(
      "tag benchmark iterations=\{count}, median_ms=\{samples[2]}, samples=\{Repr(samples)}, peak_rss_bytes=\{@platform.peak_ram_used_in_bytes()}",
    )
  }
}

///|
fn put_varint(out : @buffer.Buffer, n : Int32) -> Unit {
  let mut value = n
  while value >= 128 {
    out.write_byte(((value & 127) | 128).to_byte())
    value = value >> 7
  }
  out.write_byte(value.to_byte())
}

///|
fn put_message(out : @buffer.Buffer, field : Int32, data : Bytes) -> Unit {
  put_varint(out, field * 8 + 2)
  put_varint(out, data.length())
  out.write_bytesview(data[:])
}

///|
fn put_block(out : @buffer.Buffer, kind : Bytes, data : Bytes) -> Unit {
  let blob = @buffer.Buffer()
  put_message(blob, 1, data)
  let header = @buffer.Buffer()
  put_message(header, 1, kind)
  header.write_byte(24)
  put_varint(header, blob.length())
  out.write_uint_be(header.length().reinterpret_as_uint())
  out.write_bytesview(header.to_bytes()[:])
  out.write_bytesview(blob.to_bytes()[:])
}

///|
fn way_block(count : Int32) -> Bytes {
  let strings = @buffer.Buffer()
  for tag in [b"", b"highway", b"residential", b"maxspeed", b"30"] {
    put_message(strings, 1, tag)
  }
  let group = @buffer.Buffer()
  for id in 1..<=count {
    let way = @buffer.Buffer()
    way.write_byte(8)
    put_varint(way, id)
    put_message(way, 2, b"\x01\x03")
    put_message(way, 3, b"\x02\x04")
    put_message(way, 8, b"\x02\x02")
    put_message(group, 3, way.to_bytes())
  }
  let block = @buffer.Buffer()
  put_message(block, 1, strings.to_bytes())
  put_message(block, 2, group.to_bytes())
  let out = @buffer.Buffer()
  put_block(out, b"OSMHeader", b"\x22\x0eOsmSchema-V0.6")
  put_block(out, b"OSMData", block.to_bytes())
  out.to_bytes()
}

///|
// Record one homogeneous way outside the timed region. Replay top-level
// member traffic on fresh objects to estimate the cost of the binding.
priv enum Access {
  Read(Int32, @lua.Value)
  Write(Int32, @lua.Value, @lua.Value)
  Call(Int32, @lua.Value, Array[@lua.Value])
}

///|
fn way_accesses(
  ctx : LuaScriptingContext,
  way : @osmium.Way,
) -> Array[Access] raise {
  let objects = ctx.get_objects()
  let args = ctx.element_args(
    objects.way.wrap(way),
    objects.result_way.wrap(@profile_api.ExtractionWay::new()),
    @osm_ext.ExtractionRelationContainer::new(),
    objects.relations,
  )
  let accesses = []
  for index in [1, 2] {
    let meta = ctx.state.vm().get_metatable(args[index]).unwrap()
    let read = meta.get_str("__index")
    let write = meta.get_str("__newindex")
    meta.set_str(
      "__index",
      @lua.Value::native("read", (vm, params) => {
        let key = params[1]
        let value = vm.call(read, params)[0]
        if value is Function(_) {
          [
            @lua.Value::native("call", (inner, actual) => {
              accesses.push(Call(index, key, actual[1:].to_owned()))
              inner.call(value, actual)
            }),
          ]
        } else {
          accesses.push(Read(index, key))
          [value]
        }
      }),
    )
    meta.set_str(
      "__newindex",
      @lua.Value::native("write", (vm, params) => {
        accesses.push(Write(index, params[1], params[2]))
        vm.call(write, params)
      }),
    )
  }
  ctx.call_element(ctx.way_function, args)
  accesses
}

///|
fn access_counts(accesses : Array[Access]) -> (Int32, Int32, Int32) {
  let mut reads = 0
  let mut writes = 0
  let mut calls = 0
  for access in accesses {
    match access {
      Read(_, _) => reads += 1
      Write(_, _, _) => writes += 1
      Call(_, _, _) => calls += 1
    }
  }
  (reads, writes, calls)
}

///|
fn call_argument_count(accesses : Array[Access]) -> Int32 {
  let mut count = 0
  for access in accesses {
    match access {
      Call(_, _, args) => count += args.length()
      _ => ()
    }
  }
  count
}

///|
fn measure_ways(
  ctx : LuaScriptingContext,
  ways : Array[@osmium.Way],
  callback : @lua.Value,
) -> Double raise {
  let original = ctx.way_function
  ctx.way_function = callback
  defer {
    ctx.way_function = original
  }
  let relations = @osm_ext.ExtractionRelationContainer::new()
  let start = @bench.monotonic_clock_start()
  let mut speed = 0.0
  for way in ways {
    let result = ctx.evaluate_way(way, relations)
    speed += result.forward_speed + result.backward_speed
  }
  let ms = @bench.monotonic_clock_end(start) / 1000.0
  assert_eq(speed, ways.length().to_double() * 48.0)
  ms
}

///|
test "single worker synthetic way decode, binding replay and profile" {
  let env = Sol2ScriptingEnvironment::new("src/lua_runtime/testdata/car.lua", [])
  let ctx = env.get_context()
  for count in [256, 1024] {
    let input = way_block(count)
    let decode = []
    let binding = []
    let profile = []
    let mut reads = 0
    let mut writes = 0
    let mut calls = 0
    let mut parameters = 0
    for _ in 0..<5 {
      let start = @bench.monotonic_clock_start()
      let reader = @osmium.Reader::new(
        @osmium.BytesSource::new(input),
        format=Pbf,
        read_meta=false,
      )
      let ways = reader.read().unwrap().ways()
      assert_true(reader.read() is None)
      reader.close()
      decode.push(@bench.monotonic_clock_end(start) / 1000.0)
      assert_eq(ways.length(), count)
      for i, way in ways {
        assert_eq(way.id, (i + 1).to_int64())
      }
      let accesses = way_accesses(ctx, ways[0])
      let (sample_reads, sample_writes, sample_calls) = access_counts(accesses)
      reads = sample_reads
      writes = sample_writes
      calls = sample_calls
      parameters = call_argument_count(accesses)
      let replay = @lua.Value::native("replay", (vm, args) => {
        for access in accesses {
          match access {
            Read(i, key) => ignore(vm.index(args[i], key))
            Write(i, key, value) => vm.set_index(args[i], key, value)
            Call(i, key, params) => {
              let receiver = args[i]
              ignore(vm.call(vm.index(receiver, key), [receiver, ..params]))
            }
          }
        }
        []
      })
      binding.push(measure_ways(ctx, ways, replay))
      profile.push(measure_ways(ctx, ways, ctx.way_function))
    }
    decode.sort()
    binding.sort()
    profile.sort()
    let total = decode[2] + profile[2]
    let remainder = profile[2] - binding[2]
    println(
      "PBF \{count} median ms decode=\{decode[2]} binding=\{binding[2]} car=\{profile[2]} samples=\{Repr(profile)}",
    )
    println(
      "Estimated % decode=\{100.0 * decode[2] / total} binding replay=\{100.0 * binding[2] / total} profile remainder=\{100.0 * remainder / total}",
    )
    println(
      "per way operations reads=\{reads} writes=\{writes} method_calls=\{calls} method_parameters=\{parameters} method_argument_array_materializations=0",
    )
    println(
      "per way ms decode=\{decode[2] / count.to_double()} binding=\{binding[2] / count.to_double()} profile=\{profile[2] / count.to_double()}",
    )
  }
}
