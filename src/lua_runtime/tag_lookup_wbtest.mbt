// MoonRoute infrastructure, no OSRM source.

///|
test "live way tag binding preserves value and error semantics" {
  let context = LuaScriptingContext::new(
    @profile_api.LocationDependentData::new([]),
    @extractor_main.DrivingSideIndex::new(Off),
  )
  let buffer = @osmium.Buffer::new()
  ignore(
    buffer.add_way(id=1L, nodes=[], tags=[
      ("highway", "residential"),
      ("empty", ""),
    ]),
  )
  let binding = context.get_objects().way
  let way = buffer.ways()[0]
  let run = context.state.load(
    b"local w=...\nlocal function get(k,d) return (w:get_value_by_key(k,d)) end\nreturn get('highway',false),get('empty',false),get('missing'),get('missing',''),get('missing','fallback'),get('\\255','bytes'),get('missing','\\255')",
    "tags.lua",
  )
  let expected = [
    Some("residential"),
    None,
    None,
    None,
    Some("fallback"),
    Some("bytes"),
    Some("�"),
  ]
  for object in [binding.wrap_lazy(way), binding.wrap(way)] {
    assert_eq(
      context.state.call(run, [object]).map(value => value.as_string()),
      expected,
    )
  }
  let run = context.state.load(
    b"local w=...\nlocal function get() return (w:get_value_by_key('missing',false)) end\nlocal ok,err=pcall(get); return ok,err",
    "tags.lua",
  )
  let fast = context.state.call(run, [binding.wrap_lazy(way)])
  let ordinary = context.state.call(run, [binding.wrap(way)])
  assert_eq(fast[0].as_bool(), Some(false))
  assert_true(fast[1].as_string().unwrap().contains("bad argument #2"))
  assert_true(fast[1].raw_equal(ordinary[1]))
}
