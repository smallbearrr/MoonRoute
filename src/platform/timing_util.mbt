// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/timing_util.hpp

///|
pub struct Timer {
  start : @bench.Timestamp
  elapsed_microseconds : Double
}

///|
pub fn Timer::start() -> Timer {
  { start: @bench.monotonic_clock_start(), elapsed_microseconds: 0.0, }
}

///|
pub fn Timer::stop(self : Timer) -> Timer {
  { ..self, elapsed_microseconds: @bench.monotonic_clock_end(self.start), }
}

///|
pub fn Timer::nsec(self : Timer) -> Int64 {
  (self.elapsed_microseconds * 1000.0).to_int64()
}

///|
pub fn Timer::usec(self : Timer) -> Int64 {
  self.elapsed_microseconds.to_int64()
}

///|
pub fn Timer::msec(self : Timer) -> Double {
  0.000001 * self.nsec().to_double()
}

///|
pub fn Timer::sec(self : Timer) -> Double {
  0.000001 * self.usec().to_double()
}

///|
pub fn Timer::min(self : Timer) -> Int64 {
  self.usec() / 60000000
}

///|
pub fn timer_nsec(start : Int64, stop : Int64) -> Int64 {
  stop - start
}

///|
pub fn timer_usec(start : Int64, stop : Int64) -> Int64 {
  (stop - start) / 1000
}

///|
pub fn timer_msec(start : Int64, stop : Int64) -> Double {
  0.000001 * (stop - start).to_double()
}

///|
pub fn timer_sec(start : Int64, stop : Int64) -> Double {
  0.000001 * ((stop - start) / 1000).to_double()
}

///|
pub fn timer_min(start : Int64, stop : Int64) -> Int64 {
  (stop - start) / 60000000000
}
