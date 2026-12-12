// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/io_config.hpp, src/storage/io_config.cpp

///|
pub struct IOConfig {
  pub mut base_path : String
  required_input_files : Array[String]
  optional_input_files : Array[String]
  output_files : Array[String]
}

///|
pub fn IOConfig::new(
  required_input_files : Array[String],
  optional_input_files : Array[String],
  output_files : Array[String],
) -> IOConfig {
  {
    base_path: "",
    required_input_files: required_input_files.copy(),
    optional_input_files: optional_input_files.copy(),
    output_files: output_files.copy(),
  }
}

///|
/// Copies the configuration by value, including independent file lists.
pub fn IOConfig::copy(self : IOConfig) -> IOConfig {
  {
    base_path: self.base_path,
    required_input_files: self.required_input_files.copy(),
    optional_input_files: self.optional_input_files.copy(),
    output_files: self.output_files.copy(),
  }
}

///|
fn is_configured(file_name : String, paths : Array[String]) -> Bool {
  for path in paths {
    if path.has_suffix(file_name) {
      return true
    }
  }
  false
}

///|
pub fn IOConfig::get_path(self : IOConfig, file_name : String) -> String raise {
  if !is_configured(file_name, self.required_input_files) &&
    !is_configured(file_name, self.optional_input_files) &&
    !is_configured(file_name, self.output_files) {
    raise @base.exception(
      "Tried to access file which is not configured: \{file_name}",
    )
  }
  self.base_path + file_name
}

///|
pub fn IOConfig::is_required_configured_input(
  self : IOConfig,
  file_name : String,
) -> Bool {
  is_configured(file_name, self.required_input_files)
}

///|
pub fn IOConfig::list_input_files(self : IOConfig) -> String {
  self.list_input_files_with_seen(Map([]))
}

///|
pub fn IOConfig::list_input_files_with_seen(
  self : IOConfig,
  seen : Map[String, Bool],
) -> String {
  let output = StringBuilder()
  for path in self.required_input_files {
    if path != "" && !seen.contains(path) {
      seen[path] = true
      output.write_string("required \{path}\n")
    }
  }
  for path in self.optional_input_files {
    if !seen.contains(path) {
      seen[path] = true
      output.write_string("optional \{path}\n")
    }
  }
  output.to_string()
}

///|
pub fn IOConfig::get_missing_files(self : IOConfig) -> Array[String] raise {
  let missing = []
  for file_name in self.required_input_files {
    let full_path = self.base_path + file_name
    if !@sys.is_regular_file(full_path) {
      missing.push(full_path)
    }
  }
  missing
}

///|
pub fn IOConfig::is_valid(self : IOConfig) -> Bool raise {
  let mut valid = true
  for file_name in self.required_input_files {
    let path = self.base_path + file_name
    if !@sys.is_regular_file(path) {
      @base.Log::new(@base.LogWarning)
      .write("Missing/Broken File: " + path)
      .flush()
      valid = false
    }
  }
  valid
}

///|
pub fn IOConfig::use_default_output_names(
  self : IOConfig,
  base : String,
) -> Unit {
  for extension in [".osm.bz2", ".osm.pbf", ".osm.xml", ".pbf", ".osm", ".osrm"] {
    if base.find(extension) is Some(index) {
      self.base_path = base[:index].to_owned() +
        base[index + extension.length():].to_owned()
      return
    }
  }
  self.base_path = base
}
