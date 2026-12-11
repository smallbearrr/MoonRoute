// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/percent.hpp

///|
/// A progress reporter corresponding to `util::Percent`.
///
/// `is_terminal` is supplied by native callers when stdout terminal detection
/// is available. The default is false so this type also works on wasm-gc.
pub struct Percent {
  priv mut log : Log
  priv mut current_value : UInt32
  priv mut max_value : UInt32
  priv mut percent_interval : UInt32
  priv mut next_threshold : UInt32
  priv mut last_percent : UInt32
  priv mut step : UInt32
  priv is_terminal : () -> Bool
}

///|
pub fn Percent::new(
  log : Log,
  max_value : UInt32,
  step~ : UInt32 = 5,
  is_terminal~ : () -> Bool = () => false,
) -> Percent {
  let result = {
    log,
    current_value: 0,
    max_value: 0,
    percent_interval: 0,
    next_threshold: 0,
    last_percent: 0,
    step: 0,
    is_terminal,
  }
  result.reinit(max_value, step~)
  result
}

///|
pub fn Percent::reinit(
  self : Percent,
  max_value : UInt32,
  step~ : UInt32 = 5,
) -> Unit {
  self.max_value = max_value
  self.current_value = 0
  self.percent_interval = max_value / 100U
  self.next_threshold = self.percent_interval
  self.last_percent = 0
  self.step = step
}

///|
pub fn Percent::print_status(self : Percent, current_value : UInt32) -> Unit {
  if current_value >= self.next_threshold {
    self.next_threshold += self.percent_interval
    let percent = current_value.to_double() / self.max_value.to_double() * 100.0
    self.print_percent(percent)
  }
  if current_value + 1U == self.max_value {
    self.log = self.log.write(" 100%")
  }
}

///|
pub fn Percent::print_increment(self : Percent) -> Unit {
  self.current_value += 1U
  self.print_status(self.current_value)
}

///|
pub fn Percent::print_addition(self : Percent, addition : UInt32) -> Unit {
  self.current_value += addition
  self.print_status(self.current_value)
}

///|
fn Percent::print_percent(self : Percent, percent : Double) -> Unit {
  while percent >= (self.last_percent + self.step).to_double() {
    self.last_percent += self.step
    if self.last_percent % 10U == 0U {
      self.log = self.log.write(" ").write("\{self.last_percent}").write("% ")
    } else {
      self.log = self.log.write(".")
    }
    if !(self.is_terminal)() {
      self.log = self.log.write("\n")
    }
  }
}
