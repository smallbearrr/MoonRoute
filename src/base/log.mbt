// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/log.hpp, src/util/log.cpp

///|
fn pad_two_digits(value : Int64) -> String {
  if value < 10L {
    "0\{value}"
  } else {
    "\{value}"
  }
}

///|
fn pad_four_digits(value : Int64) -> String {
  if value < 10L {
    "000\{value}"
  } else if value < 100L {
    "00\{value}"
  } else if value < 1000L {
    "0\{value}"
  } else {
    "\{value}"
  }
}

///|
fn timestamp_from_milliseconds(milliseconds : UInt64) -> String {
  let seconds = (milliseconds / 1000UL).to_int64()
  let days = seconds / 86400L
  let seconds_in_day = seconds % 86400L
  // Count Gregorian years in 400-year cycles starting in March.
  let shifted_days = days + 719468L
  let era = shifted_days / 146097L
  let day_of_era = shifted_days - era * 146097L
  let year_of_era = (
      day_of_era -
      day_of_era / 1460L +
      day_of_era / 36524L -
      day_of_era / 146096L
    ) /
    365L
  let mut year = year_of_era + era * 400L
  let day_of_year = day_of_era -
    (365L * year_of_era + year_of_era / 4L - year_of_era / 100L)
  let month_prime = (5L * day_of_year + 2L) / 153L
  let day = day_of_year - (153L * month_prime + 2L) / 5L + 1L
  let month = if month_prime < 10L {
    month_prime + 3L
  } else {
    month_prime - 9L
  }
  if month <= 2L {
    year += 1L
  }
  let hour = seconds_in_day / 3600L
  let minute = seconds_in_day % 3600L / 60L
  let second = seconds_in_day % 60L
  "\{pad_four_digits(year)}-\{pad_two_digits(month)}-\{pad_two_digits(day)}T\{pad_two_digits(hour)}:\{pad_two_digits(minute)}:\{pad_two_digits(second)}"
}

///|
fn log_prefix(level : LogLevel, milliseconds : UInt64) -> String {
  let name = match level {
    LogNone => return ""
    LogError => "error"
    LogWarning => "warn"
    LogInfo => "info"
    LogDebug => "debug"
  }
  "[\{timestamp_from_milliseconds(milliseconds)}] [\{name}] "
}

///|
#derive(Compare, Eq)
pub(all) enum LogLevel {
  LogNone
  LogError
  LogWarning
  LogInfo
  LogDebug
}

///|
pub(all) struct LogPolicy {
  mut mute : Bool
  mut level : LogLevel
}

///|
let log_policy_instance : @ref.Ref[LogPolicy] = @ref.Ref::new({
  mute: true,
  level: LogInfo,
})

///|
fn log_level_value(level : LogLevel) -> Int32 {
  match level {
    LogNone => 0
    LogError => 1
    LogWarning => 2
    LogInfo => 3
    LogDebug => 4
  }
}

///|
pub fn get_instance() -> LogPolicy {
  log_policy_instance.val
}

///|
pub fn LogPolicy::unmute(_self : LogPolicy) -> Unit {
  log_policy_instance.val.mute = false
}

///|
pub fn LogPolicy::mute(_self : LogPolicy) -> Unit {
  log_policy_instance.val.mute = true
}

///|
pub fn LogPolicy::is_mute(_self : LogPolicy) -> Bool {
  log_policy_instance.val.mute
}

///|
pub fn LogPolicy::get_level(_self : LogPolicy) -> LogLevel {
  log_policy_instance.val.level
}

///|
pub fn LogPolicy::set_level(_self : LogPolicy, level : LogLevel) -> Unit {
  log_policy_instance.val.level = level
}

///|
pub fn LogPolicy::set_level_name(_self : LogPolicy, level : String) -> Unit {
  match level.to_upper() {
    "NONE" => log_policy_instance.val.level = LogNone
    "ERROR" => log_policy_instance.val.level = LogError
    "WARNING" => log_policy_instance.val.level = LogWarning
    "INFO" => log_policy_instance.val.level = LogInfo
    "DEBUG" => log_policy_instance.val.level = LogDebug
    _ => log_policy_instance.val.level = LogInfo
  }
}

///|
pub fn get_levels() -> String {
  "NONE, ERROR, WARNING, INFO, DEBUG"
}

///|
pub(all) struct Log {
  level : LogLevel
  mut buffer : String
  unbuffered : Bool
  prefix : String
  mut finished : Bool
}

///|
pub fn Log::new(level : LogLevel) -> Log {
  new_log(level, false, @env.now)
}

///|
fn new_log(level : LogLevel, unbuffered : Bool, clock : () -> UInt64) -> Log {
  let prefix = if log_is_wanted(level) {
    log_prefix(level, clock())
  } else {
    ""
  }
  { level, buffer: "", unbuffered, prefix, finished: false, }
}

///|
fn log_is_wanted(level : LogLevel) -> Bool {
  !get_instance().mute &&
  log_level_value(level) <= log_level_value(get_instance().level) &&
  level != LogNone
}

///|
pub fn Log::write(self : Log, text : String) -> Log {
  if !self.finished && log_is_wanted(self.level) {
    self.buffer += text
  }
  self
}

///|
fn Log::flush_to(
  self : Log,
  stdout : (String) -> Unit,
  stderr : (String) -> Unit,
) -> Unit {
  if self.finished {
    return
  }
  self.finished = true
  if log_is_wanted(self.level) {
    let line = self.prefix + self.buffer
    match self.level {
      LogError | LogWarning => stderr(line)
      LogInfo | LogDebug => stdout(line)
      LogNone => ()
    }
  }
}

///|
/// Finish the log by emitting its line and a trailing newline.
/// Call this explicitly when the log statement ends, or use `defer log.flush()`.
pub fn Log::flush(self : Log) -> Unit {
  self.flush_to(write_stdout, write_stderr)
}

///|
pub fn Log::content(self : Log) -> String {
  self.buffer
}

///|
pub fn Log::get_mutex(_self : Log) -> Unit {

}

///|
pub type Manip = String

///|
pub(all) struct UnbufferedLog {
  log : Log
}

///|
pub fn UnbufferedLog::new(level : LogLevel) -> UnbufferedLog {
  { log: new_log(level, true, @env.now), }
}

///|
pub fn UnbufferedLog::write(
  self : UnbufferedLog,
  text : String,
) -> UnbufferedLog {
  self.log.write(text) |> ignore
  self
}

///|
/// Finish the line explicitly. The console writers emit complete lines.
pub fn UnbufferedLog::flush(self : UnbufferedLog) -> Unit {
  self.log.flush()
}

///|
pub fn UnbufferedLog::UnbufferedLog(level : LogLevel) -> UnbufferedLog {
  UnbufferedLog::new(level)
}
