// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/log.hpp, src/util/log.cpp

///|
fn write_stdout(message : String) -> Unit {
  println(message)
}

///|
fn write_stderr(message : String) -> Unit {
  eprintln(message)
}
