// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/timed_histogram.hpp, src/util/timed_histogram.cpp

///|
let histogram_operation : @ref.Ref[Int32] = @ref.Ref::new(0)

///|
pub(all) struct TimedHistogram {
  time_bin_size : Int32
  index_bin_size : Int32
  mut offsets : Array[Int32]
  mut counters : Array[UInt32]
}

///|
pub fn TimedHistogram::new(
  time_bin_size : Int32,
  index_bin_size : Int32,
) -> TimedHistogram {
  { time_bin_size, index_bin_size, offsets: [], counters: [], }
}

///|
pub fn TimedHistogram::count(self : TimedHistogram, pos : Int32) -> Unit {
  let frame_index = histogram_operation.val / self.time_bin_size
  histogram_operation.val += 1
  while self.offsets.length() <= frame_index {
    self.offsets.push(self.counters.length())
  }
  let counter_index = self.offsets[self.offsets.length() - 1] +
    pos / self.index_bin_size
  while counter_index >= self.counters.length() {
    self.counters.push(0U)
  }
  self.counters[counter_index] += 1U
}

///|
pub fn TimedHistogram::dump_csv(self : TimedHistogram) -> String {
  if self.offsets.is_empty() {
    return ""
  }
  let mut output = ""
  for frame_index in 0..<self.offsets.length() {
    let begin = self.offsets[frame_index]
    let end = if frame_index + 1 < self.offsets.length() {
      self.offsets[frame_index + 1]
    } else {
      self.counters.length()
    }
    for counter_index in begin..<end {
      let count = self.counters[counter_index]
      if count > 0U {
        let bin_index = counter_index - begin
        output += "\{frame_index * self.time_bin_size},\{bin_index * self.index_bin_size},\{count}\n"
      }
    }
  }
  output
}
