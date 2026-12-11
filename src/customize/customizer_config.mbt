// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/customizer_config.hpp

///|
pub(all) struct CustomizationConfig {
  priv io_config : @io.IOConfig
  pub mut base_path : String
  pub mut output_path : String
  pub mut requested_num_threads : UInt32
  pub mut updater_config : @updater.UpdaterConfig
}

///|
pub fn CustomizationConfig::new() -> CustomizationConfig {
  {
    io_config: @io.IOConfig::new(
      [
        ".osrm.ebg", ".osrm.partition", ".osrm.cells", ".osrm.ebg_nodes", ".osrm.properties",
        ".osrm.enw",
      ],
      [],
      [".osrm.cell_metrics", ".osrm.mldgr"],
    ),
    base_path: "",
    output_path: "",
    requested_num_threads: 0,
    updater_config: @updater.UpdaterConfig::new(),
  }
}

///|
pub fn CustomizationConfig::use_default_output_names(
  self : CustomizationConfig,
  base : String,
) -> Unit {
  self.io_config.use_default_output_names(base)
  self.base_path = self.io_config.base_path
  self.updater_config.use_default_output_names(base)
}

///|
pub fn CustomizationConfig::get_path(
  self : CustomizationConfig,
  file_name : String,
) -> String raise {
  let _ = self.io_config.get_path(file_name)
  self.base_path + file_name
}

///|
pub fn CustomizationConfig::is_required_configured_input(
  self : CustomizationConfig,
  file_name : String,
) -> Bool {
  self.io_config.is_required_configured_input(file_name)
}

///|
pub fn CustomizationConfig::list_input_files(
  self : CustomizationConfig,
) -> String {
  self.io_config.list_input_files()
}

///|
pub fn CustomizationConfig::list_input_files_with_seen(
  self : CustomizationConfig,
  seen : Map[String, Bool],
) -> String {
  self.io_config.list_input_files_with_seen(seen)
}

///|
pub fn CustomizationConfig::get_missing_files(
  self : CustomizationConfig,
) -> Array[String] raise {
  let missing_files = []
  for
    file_name in [
      ".osrm.ebg", ".osrm.partition", ".osrm.cells", ".osrm.ebg_nodes", ".osrm.properties",
      ".osrm.enw",
    ] {
    let path = self.base_path + file_name
    if !@sys.is_regular_file(path) {
      missing_files.push(path)
    }
  }
  missing_files
}

///|
pub fn CustomizationConfig::is_valid(self : CustomizationConfig) -> Bool raise {
  let missing_files = self.get_missing_files()
  for path in missing_files {
    @base.Log::new(@base.LogWarning)
    .write("Missing/Broken File: " + path)
    .flush()
  }
  missing_files.is_empty()
}

///|
pub fn CustomizationConfig::get_output_path(
  self : CustomizationConfig,
  ext : String,
) -> String raise {
  let configured_path = self.get_path(ext)
  if self.output_path != "" {
    self.output_path + ext
  } else {
    configured_path
  }
}
