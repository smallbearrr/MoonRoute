// MoonRoute infrastructure, no OSRM source.

///|
priv struct Session {
  engine : @routing_api.OSRM
  network : NetworkPreview
}

///|
let session : Ref[Session?] = Ref(None)

///|
fn success() -> String {
  "{\"ok\":true}"
}

///|
fn failure(message : String) -> String {
  Json::object({ "ok": Json::boolean(false), "error": Json::string(message) }).stringify()
}

///|
fn error_message(error : Error) -> String {
  match error {
    @base.Exception(message) => message
    _ => error.to_string()
  }
}

///|
fn dataset_config(path : String) -> @storage.StorageConfig {
  let path = vfs_path(path)
  let base = match path[:].strip_suffix(".osrm") {
    Some(base_path) => base_path.to_owned()
    None => path
  }
  // The constructor removes the first occurrence of its highest-priority
  // extension. Give it a leading extension to remove before the base path.
  @storage.StorageConfig::from_path(".osm.bz2" + base)
}

///|
pub fn open(config_json : String) -> String {
  try {
    let options = request_object(config_json)
    guard options.get("path") is Some(String(path)) &&
      !path.is_empty() &&
      !path.contains_code_unit(0) else {
      raise @base.exception("path must be a non-empty string")
    }
    let config = @routing_api.EngineConfig::new()
    config.algorithm = match options.get("algorithm") {
      None | Some(String("ch" | "CH")) => CH
      Some(String("mld" | "MLD")) => MLD
      _ => raise @base.exception("algorithm must be ch or mld")
    }
    config.storage_config = dataset_config(path)
    config.use_shared_memory = false
    config.use_mmap = false
    let extensions = match config.algorithm {
      CH => [".osrm.hsgr"]
      MLD =>
        [".osrm.partition", ".osrm.cells", ".osrm.cell_metrics", ".osrm.mldgr"]
    }
    let missing = config.storage_config.get_missing_files()
    for extension in extensions {
      let file = config.storage_config.get_path(extension)
      if !@sys.is_regular_file(file) {
        missing.push(file)
      }
    }
    guard missing.is_empty() else {
      raise @base.exception("Required files are missing: " + missing.join(", "))
    }
    let engine = @routing_api.OSRM::new(config)
    errdefer engine.close()
    let network = load_preview(config.storage_config)
    if session.val is Some(previous) {
      previous.engine.close()
    }
    session.val = Some({ engine, network, })
    success()
  } catch {
    error => failure(error_message(error))
  }
}

///|
pub fn close() -> String {
  uploaded_preview.val = None
  if session.val is Some(current) {
    session.val = None
    current.engine.close() catch {
      error => return failure(error_message(error))
    }
  }
  success()
}

///|
pub fn version() -> String {
  @base.VERSION
}
