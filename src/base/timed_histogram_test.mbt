// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/timed_histogram.hpp

///|
test "timed histogram counts sequential calls" {
  let histogram = TimedHistogram::new(1000, 1)
  for _ in 0..<200 {
    histogram.count(0)
  }
  assert_eq(histogram.dump_csv(), "0,0,200\n")
}
