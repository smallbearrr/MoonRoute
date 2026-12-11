// MoonRoute infrastructure, no OSRM source.

///|
test "library corpus" {
  for entry in corpus_cases {
    let (name, source, expected, expected_error) = entry
    let category = name.split("/").next().unwrap().to_owned()
    let filename = name.split("/").last().unwrap().to_owned() + ".lua"
    let state = @vm.State::new()
    @stdlib.open_all(state)
    state.set_getenv(fn(name) {
      match name {
        "LUATEST_NAME" => Some("reader")
        "LUATEST_EMPTY" => Some("")
        _ => None
      }
    })
    state.set_file_reader(fn(path) {
      let path = if path.has_prefix("./") { path[2:].to_owned() } else { path }
      let key = category + "/" + path
      for file in corpus_files {
        if file.0 == key {
          return Some(@utf8.encode(file.1))
        }
      }
      None
    })
    let mut actual_error : String? = None
    ignore(
      state.do_string(@utf8.encode(source), "@" + filename) catch {
        error => {
          actual_error = Some(error.message() + "\n")
          []
        }
      },
    )
    if actual_error != expected_error {
      fail(name + " error=" + actual_error.unwrap_or("none"))
    }
    let actual_stdout = @utf8.decode_lossy(state.take_stdout())
    if actual_stdout != expected {
      fail(name + " stdout=" + actual_stdout)
    }
  }
}
