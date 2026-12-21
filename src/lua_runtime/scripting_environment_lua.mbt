// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/scripting_environment_lua.hpp, src/extractor/scripting_environment_lua.cpp

///|
pub const SUPPORTED_MIN_API_VERSION : Int32 = 0

///|
pub const SUPPORTED_MAX_API_VERSION : Int32 = 4

///|
pub(all) struct LuaScriptingContext {
  properties : @model.ProfileProperties
  raster_sources : @profile_api.RasterContainer
  state : @lua.State
  mut has_turn_penalty_function : Bool
  mut has_node_function : Bool
  mut has_way_function : Bool
  mut has_segment_function : Bool
  mut has_relation_function : Bool
  mut api_version : Int32
  mut profile_table : @lua.Table
  mut turn_function : @lua.Value
  mut way_function : @lua.Value
  mut node_function : @lua.Value
  mut segment_function : @lua.Value
  mut relation_function : @lua.Value
  location_dependent_data : @profile_api.LocationDependentData
  driving_side_index : @extractor_main.DrivingSideIndex
  mut last_location_point : @profile_api.PointT
  mut last_location_indexes : Array[Int32]
  priv mut objects : LuaObjects?
  priv mut turn_binding : @lua.UserType[@ref.Ref[@profile_api.ExtractionTurn]]?
  priv mut turn_argument : @lua.Value?
  priv mut turn_reference : @ref.Ref[@profile_api.ExtractionTurn]?
  priv legacy_turn_arguments : Array[@lua.Value]
  priv turn_arguments : Array[@lua.Value]
  priv profile_turn_arguments : Array[@lua.Value]
  priv mut block_obstacles : Array[(Int64, @osm_ext.Obstacle)]?
  priv mut checked_car_profile : Bool
  priv owner_pid : Int32
  priv mut element_arguments : Array[@lua.Value]?
}

///|
/// Create a context whose callbacks can be set directly or loaded into its Lua state.
pub fn LuaScriptingContext::new(
  location_dependent_data : @profile_api.LocationDependentData,
  driving_side_index : @extractor_main.DrivingSideIndex,
) -> LuaScriptingContext {
  {
    properties: @model.ProfileProperties::new(),
    raster_sources: @profile_api.RasterContainer::new(),
    state: @lua.State::new(),
    has_turn_penalty_function: false,
    has_node_function: false,
    has_way_function: false,
    has_segment_function: false,
    has_relation_function: false,
    api_version: SUPPORTED_MAX_API_VERSION,
    profile_table: @lua.Table::new(),
    turn_function: Nil,
    way_function: Nil,
    node_function: Nil,
    segment_function: Nil,
    relation_function: Nil,
    location_dependent_data,
    driving_side_index,
    last_location_point: @geometry.Point::{ x: 0.0, y: 180.0, },
    last_location_indexes: [],
    objects: None,
    turn_binding: None,
    turn_argument: None,
    turn_reference: None,
    legacy_turn_arguments: [Nil],
    turn_arguments: [Nil],
    profile_turn_arguments: [Nil, Nil],
    block_obstacles: None,
    checked_car_profile: false,
    owner_pid: @sys.shm_process_id(),
    element_arguments: None,
  }
}

///|
fn is_lua_callable(state : @lua.State, value : @lua.Value) -> Bool {
  let vm = state.vm()
  let mut target = value
  // Match the VM's limit for following __call chains.
  for _ in 0..<2000 {
    if target is Function(_) {
      return true
    }
    guard vm.get_metatable(target) is Some(meta) else { return false }
    target = meta.get_str("__call")
  }
  target is Function(_)
}

///|
pub struct Sol2ScriptingEnvironment {
  priv file_name : String
  priv location_dependent_data : @profile_api.LocationDependentData
  priv driving_side_index : @extractor_main.DrivingSideIndex
  priv shared : @profile_api.ScriptingEnvironmentState
  priv mut context : LuaScriptingContext?
}

///|
/// Store the profile path and load the script when a Lua context is first needed.
pub fn Sol2ScriptingEnvironment::new(
  file_name : String,
  location_dependent_data_paths : Array[String],
  driving_side_mode~ : @extractor_main.Mode = Off,
) -> Self raise {
  let location_dependent_data = @profile_api.LocationDependentData::new(
    location_dependent_data_paths,
  )
  let classifier : &@extractor_main.Index? = match driving_side_mode {
    Off => None
    Auto | Always =>
      Some(DrivingSideClassifier::from_geojson(driving_side_geojson))
  }
  let driving_side_index = @extractor_main.DrivingSideIndex::new(
    driving_side_mode,
    classifier~,
  )
  @base.Log::new(@base.LogInfo).write("Using script \{file_name}").flush()
  {
    file_name,
    location_dependent_data,
    driving_side_index,
    shared: @profile_api.ScriptingEnvironmentState::new(),
    context: None,
  }
}

///|
fn lua_error(error : @lua.LuaError) -> @base.Exception {
  @sys.flush_stdout()
  let log = @base.UnbufferedLog::new(@base.LogError).write(error.message())
  let trace = @lua.error_trace(error)
  if trace != "" {
    let frames = trace[:].strip_suffix("\n").unwrap_or(trace[:])
    ignore(log.write("\nstack traceback:\n\{frames}"))
  }
  log.flush()
  @base.exception("Lua error (see stderr for traceback)")
}

///|
fn host_error(error : Error) -> @lua.LuaError {
  @lua.LuaError::LuaError(@lua.Value::str(error.to_string()), "")
}

///|
fn read_lua_file(path : String) -> Bytes? {
  try {
    let descriptor = @sys.fileio_open(path, false, false, false, false, false)
    defer (@sys.fileio_close(descriptor) catch { _ => () })
    let data = Buffer()
    let chunk = Bytes::make(8192, 0)
    while true {
      let length = @sys.fileio_read(descriptor, chunk, 8192L).to_int()
      if length == 0 {
        break
      }
      data.write_bytesview(chunk[:length])
    }
    Some(data.to_bytes())
  } catch {
    _ => None
  }
}

///|
fn write_lua_output(descriptor : Int32, bytes : Bytes) -> Unit {
  let mut written = 0
  while written < bytes.length() {
    let chunk = if written == 0 { bytes } else { bytes[written:].to_owned() }
    let length = @sys.fileio_write(descriptor, chunk, chunk.length().to_int64()) catch {
      _ => return
    }
    if length == 0L {
      return
    }
    written += length.to_int()
  }
}

///|
fn Sol2ScriptingEnvironment::get_context(
  self : Self,
) -> LuaScriptingContext raise {
  if self.context is Some(context) {
    return context
  }
  let context = LuaScriptingContext::new(
    self.location_dependent_data,
    self.driving_side_index,
  )
  context.init(self.file_name, self.shared)
  self.context = Some(context)
  context
}

///|
fn LuaScriptingContext::init(
  self : Self,
  file_name : String,
  shared : @profile_api.ScriptingEnvironmentState,
) -> Unit raise {
  let state = self.state
  let canonical_path = @sys.fs_realpath(file_name)
  let script_dir = @path.Path(canonical_path).dirname().to_string()
  let checked_modules : Map[String, Bool] = Map([])
  let mut known_profile = true
  let mut checked_entry = false
  let mut loading_profile = true
  state.set_file_reader(path => {
    let source = read_lua_file(path)
    if loading_profile && known_profile && source is Some(bytes) {
      if path == file_name {
        known_profile = matches_block_profile_entry(bytes)
        checked_entry = known_profile
      } else {
        let name = path[:]
          .strip_prefix(script_dir + "/")
          .map(name => name.to_owned())
          .unwrap_or("")
        known_profile = matches_block_profile_module(name, bytes)
        checked_modules[name] = true
      }
    }
    source
  })
  state.set_getenv(@sys.fs_getenv)
  state.set_stdout(bytes => {
    // Flush buffered log lines before writing Lua's bytes to the same stream.
    @sys.flush_stdout()
    write_lua_output(1, bytes)
  })
  state.set_stderr(bytes => write_lua_output(2, bytes))
  bind_helpers(state)
  bind_enums(state)
  let objects = self.get_objects(obstacles=shared.obstacle_map)
  bind_shared(self, shared, objects)
  let props = bind_properties(state)
  let raster = bind_raster(state).wrap(self.raster_sources)
  state.set_global("properties", props.wrap(self.properties))
  state.add_script_dir(script_dir) catch {
    error => raise lua_error(error)
  }
  let returned = state.run_file(file_name).get(0).unwrap_or(Nil) catch {
      error => raise lua_error(error)
    }
  let version : Int64 = @lua.FromLua::from_lua(state.get_global("api_version")) catch {
    _ => 0L
  }
  if version < SUPPORTED_MIN_API_VERSION.to_int64() ||
    version > SUPPORTED_MAX_API_VERSION.to_int64() {
    raise @base.exception(
      "Invalid profile API version \{version} only versions from \{SUPPORTED_MIN_API_VERSION} to \{SUPPORTED_MAX_API_VERSION} are supported.",
    )
  }
  self.api_version = version.to_int()
  @base.Log::new(@base.LogInfo)
  .write("Using profile api version \{self.api_version}")
  .flush()
  self.turn_binding = Some(bind_turn(state, self.api_version))
  if self.api_version >= 2 {
    state.set_global("properties", Nil)
    guard returned is Table(function_table) else {
      raise @base.exception("Profile must return a function table.")
    }
    state.set_global("raster", raster)
    bind_constants(state, true)
    let setup = self.table_field(function_table, "setup")
    guard is_lua_callable(state, setup) else {
      raise @base.exception("Profile must have an setup() function.")
    }
    let profile = self.call(setup, []).get(0).unwrap_or(Nil)
    guard profile.as_table() is Some(profile_table) else {
      raise @base.exception("Profile setup() must return a table.")
    }
    self.profile_table = profile_table
    self.turn_function = self.table_field(function_table, "process_turn")
    self.node_function = self.table_field(function_table, "process_node")
    self.way_function = self.table_field(function_table, "process_way")
    self.segment_function = self.table_field(function_table, "process_segment")
    if self.api_version == 4 {
      self.relation_function = self.table_field(
        function_table, "process_relation",
      )
    }
    if self.table_field(profile_table, "properties").as_table() is Some(table) {
      self.read_profile_properties(table)
    }
  } else {
    self.turn_function = state.get_global("turn_function")
    self.node_function = state.get_global("node_function")
    self.way_function = state.get_global("way_function")
    self.segment_function = state.get_global("segment_function")
    if self.api_version == 1 {
      state.set_global("sources", raster)
      bind_constants(state, false)
      let source = state.get_global("source_function")
      if is_lua_callable(state, source) {
        ignore(self.call(source, []))
      }
    }
  }
  self.has_turn_penalty_function = is_lua_callable(state, self.turn_function)
  self.has_node_function = is_lua_callable(state, self.node_function)
  self.has_way_function = is_lua_callable(state, self.way_function)
  self.has_segment_function = is_lua_callable(state, self.segment_function)
  self.has_relation_function = is_lua_callable(state, self.relation_function)
  loading_profile = false
  self.checked_car_profile = known_profile &&
    checked_entry &&
    checked_modules.length() == block_profile_modules.length()
}

///|
fn LuaScriptingContext::get_objects(
  self : Self,
  obstacles? : @osm_ext.ObstacleMap,
) -> LuaObjects raise @base.Exception {
  if self.objects is Some(objects) {
    return objects
  }
  let obstacle_map = match obstacles {
    Some(obstacle_map) => obstacle_map
    None => @osm_ext.ObstacleMap::new()
  }
  let objects = self.bind_objects(obstacle_map) catch {
    error => raise lua_error(error)
  }
  self.objects = Some(objects)
  objects
}

///|
fn LuaScriptingContext::call(
  self : Self,
  callback : @lua.Value,
  args : Array[@lua.Value],
) -> Array[@lua.Value] raise @base.Exception {
  self.state.call(callback, args) catch {
    error => raise self.callback_error(error)
  }
}

///|
fn LuaScriptingContext::callback_error(
  self : Self,
  error : @lua.LuaError,
) -> @base.Exception {
  if self.block_obstacles is Some(_) || @sys.shm_process_id() != self.owner_pid {
    // The parent replays the affected batch and reports Lua diagnostics.
    return @base.exception(error.message())
  }
  lua_error(error)
}

///|
fn LuaScriptingContext::table_field(
  self : Self,
  table : @lua.Table,
  key : String,
) -> @lua.Value raise @base.Exception {
  self.state.index(Table(table), @lua.Value::str(key)) catch {
    error => raise lua_error(error)
  }
}

///|
fn LuaScriptingContext::element_args(
  self : Self,
  object : @lua.Value,
  result : @lua.Value,
  relations : @osm_ext.ExtractionRelationContainer,
  binding : @lua.UserType[@osm_ext.ExtractionRelationContainer],
) -> Array[@lua.Value] {
  let arguments = self.element_arguments.unwrap_or_else(() => Array(capacity=4))
  self.element_arguments = None
  if self.api_version >= 2 && self.api_version <= 4 {
    arguments.push(Table(self.profile_table))
  }
  arguments.push(object)
  arguments.push(result)
  if self.api_version is (3 | 4) {
    arguments.push(binding.wrap_lazy(relations))
  }
  arguments
}

///|
fn LuaScriptingContext::call_element(
  self : Self,
  callback : @lua.Value,
  arguments : Array[@lua.Value],
) -> Unit raise @base.Exception {
  defer {
    arguments.clear()
    arguments.release_unused(placeholder=Nil)
    self.element_arguments = Some(arguments)
  }
  self.state.vm().call_discarding_results(callback, arguments) catch {
    error => raise self.callback_error(error)
  }
}

///|
pub fn LuaScriptingContext::process_node(
  self : Self,
  node : @osmium.Node,
  result : @profile_api.ExtractionNode,
  relations : @osm_ext.ExtractionRelationContainer,
) -> Unit raise {
  let bindings = self.get_objects()
  self.call_element(
    self.node_function,
    self.element_args(
      bindings.node.wrap_lazy(node),
      bindings.result_node.wrap_lazy(result),
      relations,
      bindings.relations,
    ),
  )
}

///|
pub fn LuaScriptingContext::process_way(
  self : Self,
  way : @osmium.Way,
  result : @profile_api.ExtractionWay,
  relations : @osm_ext.ExtractionRelationContainer,
) -> Unit raise {
  let bindings = self.get_objects()
  self.call_element(
    self.way_function,
    self.element_args(
      bindings.way.wrap_lazy(way),
      bindings.result_way.wrap_lazy(result),
      relations,
      bindings.relations,
    ),
  )
}

///|
pub fn LuaScriptingContext::process_relation(
  self : Self,
  relation : @osmium.Relation,
  relations : @osm_ext.ExtractionRelationContainer,
) -> Unit raise {
  guard self.api_version == 4 else {
    raise @base.exception(
      "Lua relation callbacks require profile API version 4",
    )
  }
  let bindings = self.get_objects()
  ignore(
    self.call(self.relation_function, [
      Table(self.profile_table),
      bindings.relation.wrap(relation),
      bindings.relations.wrap(relations),
    ]),
  )
}

///|
pub fn Sol2ScriptingEnvironment::state(
  self : Self,
) -> @profile_api.ScriptingEnvironmentState {
  self.shared
}

///|
pub fn Sol2ScriptingEnvironment::get_profile_properties(
  self : Self,
) -> @model.ProfileProperties raise {
  self.get_context().properties
}

///|
fn string_list(table : @lua.Table) -> Array[String] raise {
  let strings = []
  for (key, value) in @lua.table_entries(table) {
    match (value.as_string(), key.as_string()) {
      (Some(str), _) | (_, Some(str)) => strings.push(str)
      _ => raise @base.exception("Expected a string in profile list")
    }
  }
  strings
}

///|
fn LuaScriptingContext::get_string_list(
  self : Self,
  name : String,
) -> Array[String] raise {
  if self.api_version >= 2 &&
    self.table_field(self.profile_table, name).as_table() is Some(table) {
    string_list(table)
  } else {
    []
  }
}

///|
fn LuaScriptingContext::get_legacy_string_list(
  self : Self,
  name : String,
) -> Array[String] raise {
  let callback = self.state.get_global(name)
  let result : Array[String] = []
  if is_lua_callable(self.state, callback) {
    if self.objects is Some(bindings) {
      ignore(self.call(callback, [bindings.vector.wrap(result)]))
    }
  }
  result
}

///|
pub fn Sol2ScriptingEnvironment::get_class_names(
  self : Self,
) -> Array[String] raise {
  self.get_context().get_string_list("classes")
}

///|
pub fn Sol2ScriptingEnvironment::get_excludable_classes(
  self : Self,
) -> Array[Array[String]] raise {
  let ctx = self.get_context()
  let lists = []
  if ctx.api_version >= 2 &&
    ctx.table_field(ctx.profile_table, "excludable").as_table() is Some(table) {
    for (key, entry) in @lua.table_entries(table) {
      guard entry.as_table() is Some(inner) else {
        let index = ctx.state.tostring(key) catch {
          error => raise lua_error(error)
        }
        raise @base.exception(
          "Expected a sub-table at excludable[\{@utf8.decode_lossy(index)}]",
        )
      }
      lists.push(string_list(inner))
    }
  }
  lists
}

///|
pub fn Sol2ScriptingEnvironment::get_name_suffix_list(
  self : Self,
) -> Array[String] raise {
  let ctx = self.get_context()
  if ctx.api_version == 1 {
    ctx.get_legacy_string_list("get_name_suffix_list")
  } else {
    ctx.get_string_list("suffix_list")
  }
}

///|
pub fn Sol2ScriptingEnvironment::get_restrictions(
  self : Self,
) -> Array[String] raise {
  let ctx = self.get_context()
  if ctx.api_version == 1 {
    ctx.get_legacy_string_list("get_restrictions")
  } else {
    ctx.get_string_list("restrictions")
  }
}

///|
pub fn Sol2ScriptingEnvironment::get_relations(
  self : Self,
) -> Array[String] raise {
  let ctx = self.get_context()
  if ctx.api_version >= 3 {
    ctx.get_string_list("relation_types")
  } else {
    []
  }
}

///|
pub fn Sol2ScriptingEnvironment::has_location_dependent_data(
  self : Self,
) -> Bool {
  !self.location_dependent_data.empty()
}

///|
pub fn Sol2ScriptingEnvironment::needs_way_locations(self : Self) -> Bool {
  self.has_location_dependent_data() ||
  self.driving_side_index.needs_way_lookups()
}

///|
pub fn Sol2ScriptingEnvironment::observes_nodes_for_driving_side(
  self : Self,
) -> Bool {
  self.driving_side_index.observes_nodes()
}

///|
pub fn Sol2ScriptingEnvironment::observe_nodes_for_driving_side(
  self : Self,
  buffer : @osmium.Buffer,
) -> Unit {
  if self.observes_nodes_for_driving_side() {
    self.driving_side_index.observe_nodes(
      buffer.nodes().map(node => driving_location(node.location)),
    )
  }
}

///|
pub fn Sol2ScriptingEnvironment::process_relation(
  self : Self,
  results : @profile_api.ScriptingResults,
) -> Unit raise {
  let context = self.get_context()
  if context.has_relation_function && results.osmium_buffer is Some(buffer) {
    for item in buffer.iter() {
      if item is Relation(relation) {
        context.process_relation(relation, self.shared.relations_stash)
      }
    }
  }
}

///|
pub fn Sol2ScriptingEnvironment::process_elements(
  self : Self,
  results : @profile_api.ScriptingResults,
  restriction_parser : @profile_api.RestrictionParser,
  maneuver_override_parser : @profile_api.ManeuverOverrideRelationParser,
) -> Unit raise {
  let ctx = self.get_context()
  guard results.osmium_buffer is Some(buffer) else {
    raise @base.exception("Scripting results require an input buffer")
  }
  let empty_node_result = @profile_api.ExtractionNode::new()
  for item in buffer.iter() {
    match item {
      Node(node) => {
        ctx.evaluate_node(node, self.shared.relations_stash)
        // The result carries the node only while writing obstacles in Lua.
        results.resulting_nodes.push((node, empty_node_result))
      }
      Way(way) =>
        results.resulting_ways.push(
          (way, ctx.evaluate_way(way, self.shared.relations_stash)),
        )
      Relation(relation) => {
        let restrictions = restriction_parser.try_parse(relation)
        if !restrictions.is_empty() {
          results.resulting_restrictions.append(restrictions)
        } else if maneuver_override_parser.try_parse(relation) is Some(maneuver) {
          results.resulting_maneuver_overrides.push(maneuver)
        }
      }
      _ => ()
    }
  }
}

///|
pub fn Sol2ScriptingEnvironment::process_turn(
  self : Self,
  turn : @profile_api.ExtractionTurn,
) -> Unit raise {
  let ctx = self.get_context()
  if ctx.api_version == 0 {
    if ctx.has_turn_penalty_function {
      if turn.number_of_roads > 2 {
        ctx.legacy_turn_arguments[0] = Float(turn.angle)
        let penalty = ctx
          .call(ctx.turn_function, ctx.legacy_turn_arguments)
          .get(0)
          .unwrap_or(Nil)
        let duration : Double = @lua.FromLua::from_lua(penalty) catch {
          error => raise lua_error(error)
        }
        turn.duration = duration / 10.0
        if turn.is_u_turn {
          turn.duration += ctx.properties.get_uturn_penalty()
        }
      } else {
        turn.duration = 0.0
      }
    }
    if turn.has_traffic_light {
      turn.duration += ctx.properties.get_traffic_signal_penalty()
    }
    turn.weight = turn.duration
  } else if ctx.has_turn_penalty_function && ctx.turn_binding is Some(binding) {
    let reference = match ctx.turn_reference {
      Some(reference) => {
        reference.val = turn
        reference
      }
      None => {
        let reference : @ref.Ref[@profile_api.ExtractionTurn] = { val: turn, }
        ctx.turn_reference = Some(reference)
        reference
      }
    }
    let value = match ctx.turn_argument {
      Some(value) => value
      None => {
        let value = binding.wrap(reference)
        ctx.turn_argument = Some(value)
        value
      }
    }
    if ctx.api_version >= 2 {
      ctx.profile_turn_arguments[0] = Table(ctx.profile_table)
      ctx.profile_turn_arguments[1] = value
      ignore(ctx.call(ctx.turn_function, ctx.profile_turn_arguments))
    } else {
      ctx.turn_arguments[0] = value
      ignore(ctx.call(ctx.turn_function, ctx.turn_arguments))
    }
    if ctx.properties.fallback_to_duration {
      turn.weight = turn.duration
    } else if ctx.api_version >= 2 {
      let maximum = ctx.properties.get_max_turn_weight()
      if maximum < turn.weight {
        turn.weight = maximum
      }
    }
  }
  let lower_bound = -@base.maximal_turn_penalty.value().to_int().to_double() /
    10.0
  if turn.duration < lower_bound {
    turn.duration = lower_bound
  }
}

///|
pub fn Sol2ScriptingEnvironment::process_segment(
  self : Self,
  segment : @profile_api.ExtractionSegment,
) -> Unit raise {
  let ctx = self.get_context()
  if ctx.has_segment_function && ctx.objects is Some(bindings) {
    match ctx.api_version {
      0 => {
        defer {
          segment.weight = segment.duration
        }
        ignore(
          ctx.call(ctx.segment_function, [
            bindings.coordinate.wrap(segment.source),
            bindings.coordinate.wrap(segment.target),
            Float(segment.distance),
            Float(segment.duration),
          ]),
        )
      }
      1 =>
        ignore(ctx.call(ctx.segment_function, [bindings.segment.wrap(segment)]))
      _ =>
        ignore(
          ctx.call(ctx.segment_function, [
            Table(ctx.profile_table),
            bindings.segment.wrap(segment),
          ]),
        )
    }
  }
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn state(
  self,
) {
  self.state()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn get_profile_properties(
  self,
) {
  self.get_profile_properties()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn get_class_names(
  self,
) {
  self.get_class_names()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn get_excludable_classes(
  self,
) {
  self.get_excludable_classes()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn get_name_suffix_list(
  self,
) {
  self.get_name_suffix_list()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn get_restrictions(
  self,
) {
  self.get_restrictions()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn get_relations(
  self,
) {
  self.get_relations()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn has_location_dependent_data(
  self,
) {
  self.has_location_dependent_data()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn needs_way_locations(
  self,
) {
  self.needs_way_locations()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn observes_nodes_for_driving_side(
  self,
) {
  self.observes_nodes_for_driving_side()
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn observe_nodes_for_driving_side(
  self,
  buffer,
) {
  self.observe_nodes_for_driving_side(buffer)
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn process_relation(
  self,
  results,
) {
  self.process_relation(results)
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn process_elements(
  self,
  results,
  restriction_parser,
  maneuver_override_parser,
) {
  self.process_elements(results, restriction_parser, maneuver_override_parser)
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn process_turn(
  self,
  turn,
) {
  self.process_turn(turn)
}

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn process_segment(
  self,
  segment,
) {
  self.process_segment(segment)
}
