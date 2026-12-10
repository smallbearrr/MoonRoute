// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/geojson_debug_logger.hpp

///|
pub(all) enum LoggingScenario {
  EDefault
}

///|
pub struct GeojsonLogger[Policy] {}

///|
pub struct ScopedGeojsonLoggerGuard[Policy, Input] {
  policy : Policy
  converter : (Policy, Input) -> @json.Value raise
  state_key : String
}

///|
priv struct GeojsonLoggerState {
  mut descriptor : Int32?
  mut first : Bool
}

///|
// Each policy key and scenario indexes one active logger state.
let geojson_logger_states : Map[String, GeojsonLoggerState] = Map([])

///|
const FEATURE_COLLECTION_PREFIX = "{\n\t\"type\": \"FeatureCollection\",\n\t\"features\": [\n\t"

///|
const FEATURE_COLLECTION_SUFFIX = "\n\t]\n}"

///|
pub fn[Policy, Input] ScopedGeojsonLoggerGuard::new(
  logfile : String,
  policy_type_key : String,
  policy : Policy,
  converter : (Policy, Input) -> @json.Value raise,
  scenario~ : LoggingScenario = LoggingScenario::EDefault,
) -> ScopedGeojsonLoggerGuard[Policy, Input] {
  let state_key = geojson_logger_state_key(policy_type_key, scenario)
  ignore(geojson_logger_open(state_key, logfile))
  { policy, converter, state_key, }
}

///|
pub fn[Policy, Input] ScopedGeojsonLoggerGuard::close(
  self : ScopedGeojsonLoggerGuard[Policy, Input],
) -> Bool {
  geojson_logger_close(self.state_key)
}

///|
pub fn[Policy, Input] ScopedGeojsonLoggerGuard::write(
  self : ScopedGeojsonLoggerGuard[Policy, Input],
  input : Input,
) -> Bool raise {
  let converter = self.converter
  let policy = self.policy
  geojson_logger_write(self.state_key, input, value => converter(policy, value))
}

///|
pub fn[Policy, Input] ScopedGeojsonLoggerGuard::write_feature(
  self : ScopedGeojsonLoggerGuard[Policy, Input],
  input : Input,
) -> Bool raise {
  self.write(input)
}

///|
pub fn[Policy, Input, R] with_geojson_logger(
  logfile : String,
  policy_type_key : String,
  policy : Policy,
  converter : (Policy, Input) -> @json.Value raise,
  body : (ScopedGeojsonLoggerGuard[Policy, Input]) -> R raise?,
  scenario~ : LoggingScenario = LoggingScenario::EDefault,
) -> R raise? {
  let logger_guard = ScopedGeojsonLoggerGuard::new(
    logfile,
    policy_type_key,
    policy,
    converter,
    scenario~,
  )
  defer ignore(logger_guard.close())
  body(logger_guard)
}

///|
fn geojson_logger_state_key(
  policy_type_key : String,
  scenario : LoggingScenario,
) -> String {
  let scenario_key = match scenario {
    EDefault => "0"
  }
  policy_type_key + "\u{0}" + scenario_key
}

///|
fn geojson_logger_open(state_key : String, logfile : String) -> Bool {
  match geojson_logger_states.get(state_key) {
    Some(state) =>
      if state.descriptor is Some(_) {
        let log = @base.Log::new(@base.LogWarning)
        log
        .write(
          "Overwriting " +
          logfile +
          ". Is this desired behaviour? If this message occurs more than once rethink the location of your Logger Guard.",
        )
        .flush()
        ignore(geojson_logger_close(state_key))
      }
    None => ()
  }
  let state = match geojson_logger_states.get(state_key) {
    Some(state) => state
    None => {
      let state = GeojsonLoggerState::{ descriptor: None, first: true, }
      geojson_logger_states[state_key] = state
      state
    }
  }
  let descriptor = Some(
    @sys.fileio_open(logfile, true, true, true, false, false),
  ) catch {
    _ => None
  }
  match descriptor {
    Some(descriptor) => {
      state.descriptor = Some(descriptor)
      state.first = true
      if write_geojson_text(descriptor, FEATURE_COLLECTION_PREFIX) {
        true
      } else {
        ignore(close_descriptor(descriptor))
        state.descriptor = None
        false
      }
    }
    None => {
      state.descriptor = None
      false
    }
  }
}

///|
fn[Input] geojson_logger_write(
  state_key : String,
  input : Input,
  converter : (Input) -> @json.Value raise,
) -> Bool raise {
  let state = match geojson_logger_states.get(state_key) {
    Some(state) => state
    None =>
      raise @base.exception(
        "Trying to use the geojson printer without an open logger.",
      )
  }
  let descriptor = match state.descriptor {
    Some(descriptor) => descriptor
    None =>
      raise @base.exception(
        "Trying to use the geojson printer without an open logger.",
      )
  }
  let converted = converter(input)
  let output = StringBuilder()
  let renderer = @json.Renderer::new(output)
  match converted {
    @json.Value::Object(object) => {
      if !state.first {
        output.write_string(",\n\t\t")
      }
      renderer.render(@json.Value::Object(object))
    }
    @json.Value::Array(array) =>
      for value in array.values {
        match value {
          @json.Value::Object(object) => {
            if !state.first {
              output.write_string(",\n\t\t")
            }
            renderer.render(@json.Value::Object(object))
            state.first = false
          }
          _ =>
            raise @base.exception("GeoJSON logger arrays must contain objects.")
        }
      }
    _ =>
      raise @base.exception(
        "GeoJSON logger policies must return an object or array.",
      )
  }
  state.first = false
  write_geojson_text(descriptor, output.to_string())
}

///|
fn geojson_logger_close(state_key : String) -> Bool {
  match geojson_logger_states.get(state_key) {
    Some(state) => {
      let result = match state.descriptor {
        Some(descriptor) => {
          let footer_written = write_geojson_text(
            descriptor,
            FEATURE_COLLECTION_SUFFIX,
          )
          let closed = close_descriptor(descriptor)
          footer_written && closed
        }
        None => true
      }
      state.descriptor = None
      state.first = true
      result
    }
    None => true
  }
}

///|
fn write_geojson_text(descriptor : Int32, text : String) -> Bool {
  let bytes = @utf8.encode(text)
  let mut offset = 0
  let mut success = true
  while offset < bytes.length() && success {
    let remaining = bytes[offset:]
    let written = @sys.fileio_write(
      descriptor,
      remaining.to_owned(),
      remaining.length().to_int64(),
    ) catch {
      _ => -1L
    }
    if written <= 0L {
      success = false
    } else {
      offset += written.to_int()
    }
  }
  success
}

///|
fn close_descriptor(descriptor : Int32) -> Bool {
  try {
    @sys.fileio_close(descriptor)
    true
  } catch {
    _ => false
  }
}
