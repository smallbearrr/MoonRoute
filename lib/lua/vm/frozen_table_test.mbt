// MoonRoute infrastructure, no OSRM source.

///|
test "frozen tables reject ordinary and raw writes" {
  let state = @vm.State::new()
  let table = @vm.Table::new()
  table.set_str("value", @vm.Value::int(3L))
  table.freeze("choice")
  state.set_global("choice", @vm.Value::Table(table))
  ignore(
    state.do_string(
      (
        #|assert(type(choice) == "table" and choice.value == 3)
        #|assert(rawget(choice, "value") == 3 and choice.missing == nil)
        #|for _, write in ipairs{
        #|  function() choice.value = 4 end,
        #|  function() choice.new = 5 end,
        #|  function() rawset(choice, "value", nil) end,
        #|  function() rawset(choice, "new", 5) end
        #|} do
        #|  local ok, err = pcall(write)
        #|  assert(not ok and type(err) == "string")
        #|end
        #|assert(not pcall(setmetatable, choice, {}))
        #|assert(choice.value == 3 and choice.new == nil)
      )
      |> @utf8.encode,
      "=frozen-table",
    ),
  )
}
