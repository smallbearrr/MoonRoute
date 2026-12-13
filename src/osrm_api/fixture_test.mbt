// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/algorithm.cpp, unit_tests/library/options.cpp

///|
fn fixture_config(
  algorithm : @osrm_api.Algorithm,
  dataset : String,
) -> @osrm_api.EngineConfig raise {
  let directory = "src/osrm_api/testdata/\{dataset}"
  let base = "\{directory}/monaco.osrm"
  let storage = @osrm_api.StorageConfig::from_path(base)
  let outputs = if dataset == "ch" {
    ["hsgr"]
  } else {
    ["cells", "cell_metrics", "mldgr", "partition"]
  }
  if !storage.is_valid() ||
    !outputs
    .iter()
    .all(extension => {
      @sys.is_regular_file("\{base}.\{extension}") catch {
        _ => false
      }
    }) {
    ignore(@sys.fs_mkdir("src/osrm_api/testdata"))
    ignore(@sys.fs_mkdir(directory))
    let input = "\{directory}/monaco.osm.pbf"
    let extraction = @extractor_main.ExtractorConfig::new()
    extraction.input_path = "src/osrm_extract/testdata/monaco.osm.pbf"
    extraction.profile_path = "profiles/car.lua"
    extraction.use_default_output_names(input)
    @osrm_extract.extract(extraction)
    if dataset == "ch" {
      let contraction = @contract.ContractorConfig::new()
      contraction.use_default_output_names(input)
      contraction.requested_num_threads = 1U
      @osrm_contract.contract(contraction)
    } else {
      let partition = @partition.PartitionerConfig::new()
      partition.use_default_output_names(input)
      partition.set_requested_num_threads(1U)
      @osrm_partition.partition(partition)
      let customization = @customize.CustomizationConfig::new()
      customization.use_default_output_names(input)
      customization.requested_num_threads = 1U
      @osrm_customize.customize(customization)
    }
  }
  let config = @osrm_api.EngineConfig::new()
  config.storage_config = storage
  config.use_shared_memory = false
  config.algorithm = algorithm
  config
}

///|
fn make_osrm_fixture() -> @osrm_api.OSRM raise {
  @osrm_api.OSRM::new(fixture_config(@osrm_api.Algorithm::CH, "ch"))
}

///|
fn new_json_result() -> @ref.Ref[@osrm_api.ResultT] {
  let object : @json.Object = { values: Map([]), }
  @ref.Ref(@engine_api.ResultT::JsonObject(object))
}

///|
fn coordinate(lon : Double, lat : Double) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(lon),
    @geo.FloatLatitude(lat),
  )
}

///|
fn dummy_location() -> @geo.Coordinate {
  coordinate(7.437069, 43.749249)
}

///|
fn small_component() -> Array[@geo.Coordinate] {
  [
    coordinate(7.438023, 43.746465),
    coordinate(7.439263, 43.746543),
    coordinate(7.438190, 43.747560),
  ]
}

///|
fn big_component() -> Array[@geo.Coordinate] {
  [
    coordinate(7.415800, 43.734132),
    coordinate(7.417710, 43.736721),
    coordinate(7.421315, 43.738814),
  ]
}

///|
fn json_payload(result : @osrm_api.ResultT) -> @json.Object raise {
  match result {
    JsonObject(object) => object
    _ => fail("expected a JSON object response")
  }
}

///|
fn as_object(value : @json.Value) -> @json.Object raise {
  match value {
    Object(object) => object
    _ => fail("expected a JSON object")
  }
}

///|
fn as_array(value : @json.Value) -> Array[@json.Value] raise {
  match value {
    Array(array) => array.values
    _ => fail("expected a JSON array")
  }
}

///|
fn as_number(value : @json.Value) -> Double raise {
  match value {
    Number(number) => number.value
    _ => fail("expected a JSON number")
  }
}

///|
fn as_string(value : @json.Value) -> String raise {
  match value {
    String(string) => string.value
    _ => fail("expected a JSON string")
  }
}

///|
fn new_fb_result() -> @ref.Ref[@osrm_api.ResultT] {
  @ref.Ref(@engine_api.ResultT::FlatBufferBuilder(@flatbuffers.Builder::new()))
}

///|
fn fb_payload(result : @osrm_api.ResultT) -> @flatbuffers.Table raise {
  match result {
    FlatBufferBuilder(builder) =>
      @flatbuffers.root_table(builder.finished_bytes()[:])
    _ => fail("expected a FlatBuffers response")
  }
}

///|
fn fb_has_field(table : @flatbuffers.Table, slot : Int32) -> Bool {
  table.get_struct_bytes(slot, 0) is Some(_)
}

///|
fn[T] require_value(value : T?) -> T raise {
  match value {
    Some(value) => value
    None => fail("expected a value")
  }
}
