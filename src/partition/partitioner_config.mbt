// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/partitioner_config.hpp

///|
pub(all) struct PartitionerConfig {
  mut base_path : String
  mut output_path : String
  mut requested_num_threads : UInt32
  mut balance : Double
  mut boundary_factor : Double
  mut num_optimizing_cuts : Int32
  mut small_component_size : Int32
  mut max_cell_sizes : Array[Int32]
}

///|
pub fn PartitionerConfig::new() -> PartitionerConfig {
  {
    base_path: "",
    output_path: "",
    requested_num_threads: 0,
    balance: 1.2,
    boundary_factor: 0.25,
    num_optimizing_cuts: 10,
    small_component_size: 1000,
    max_cell_sizes: [128, 128 * 32, 128 * 32 * 16, 128 * 32 * 16 * 32],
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
pub fn PartitionerConfig::use_default_output_names(
  self : PartitionerConfig,
  base : String,
) -> Unit {
  let config = @io.IOConfig::new([], [], [])
  config.use_default_output_names(base)
  self.base_path = config.base_path
}

///|
pub fn PartitionerConfig::set_output_path(
  self : PartitionerConfig,
  output_path : String,
) -> Unit {
  self.output_path = output_path
}

///|
pub fn PartitionerConfig::set_requested_num_threads(
  self : PartitionerConfig,
  requested_num_threads : UInt32,
) -> Unit {
  self.requested_num_threads = requested_num_threads
}

///|
pub fn PartitionerConfig::set_balance(
  self : PartitionerConfig,
  balance : Double,
) -> Unit {
  self.balance = balance
}

///|
pub fn PartitionerConfig::set_boundary_factor(
  self : PartitionerConfig,
  boundary_factor : Double,
) -> Unit {
  self.boundary_factor = boundary_factor
}

///|
pub fn PartitionerConfig::set_num_optimizing_cuts(
  self : PartitionerConfig,
  num_optimizing_cuts : Int32,
) -> Unit {
  self.num_optimizing_cuts = num_optimizing_cuts
}

///|
pub fn PartitionerConfig::set_small_component_size(
  self : PartitionerConfig,
  small_component_size : Int32,
) -> Unit {
  self.small_component_size = small_component_size
}

///|
pub fn PartitionerConfig::set_max_cell_sizes(
  self : PartitionerConfig,
  max_cell_sizes : Array[Int32],
) -> Unit {
  self.max_cell_sizes = max_cell_sizes.copy()
}

///|
pub fn PartitionerConfig::get_output_path(
  self : PartitionerConfig,
  ext : String,
) -> String raise {
  let configured = is_configured(ext, [
    ".osrm.fileIndex", ".osrm.ebg_nodes", ".osrm.enw", ".osrm.hsgr", ".osrm.cnbg",
    ".osrm.ebg", ".osrm.cnbg_to_ebg", ".osrm.nbg_nodes", ".osrm.partition", ".osrm.cells",
    ".osrm.maneuver_overrides",
  ])
  if !configured {
    raise @base.exception(
      "Tried to access file which is not configured: " + ext,
    )
  }
  if self.output_path != "" {
    self.output_path + ext
  } else {
    self.base_path + ext
  }
}

///|
pub fn PartitionerConfig::list_input_files(self : PartitionerConfig) -> String {
  self.list_input_files_with_seen(Map([]))
}

///|
pub fn PartitionerConfig::list_input_files_with_seen(
  self : PartitionerConfig,
  seen : Map[String, Bool],
) -> String {
  let io_config = @io.IOConfig::new(
    [".osrm.fileIndex", ".osrm.ebg_nodes", ".osrm.enw"],
    [".osrm.hsgr", ".osrm.cnbg"],
    [],
  )
  io_config.use_default_output_names(self.base_path)
  io_config.list_input_files_with_seen(seen)
}
