// MoonRoute infrastructure, no OSRM source.

///|
// Node and way callbacks may carry state into the next element, segment or
// turn. Enable workers only for the audited script and the modules it loaded.
// The entry script is checked by content. Modules also have a relative path.
fn matches_block_profile_entry(bytes : Bytes) -> Bool {
  matches_block_profile_bytes(bytes, 19483, 0x2eb5b7807347b8f0UL)
}

///|
// Each entry gives the relative path, byte length and 64-bit FNV-1a digest.
let block_profile_modules : ReadOnlyArray[(String, Int32, UInt64)] = [
  ("lib/set.lua", 445, 0x6375e1c820069aUL),
  ("lib/sequence.lua", 253, 0x9f9bf8e4e0acf4bbUL),
  ("lib/way_handlers.lua", 30047, 0x11d02ae9cd865f72UL),
  ("lib/relations.lua", 6783, 0x5089c2acfa263f88UL),
  ("lib/obstacles.lua", 2054, 0x5da3821294706b9bUL),
  ("lib/access.lua", 1050, 0x226a506951a5dfedUL),
  ("lib/maxspeed.lua", 459, 0xfdefeccd248e3094UL),
  ("lib/utils.lua", 1005, 0xd4d112acf642dd53UL),
  ("lib/measure.lua", 2958, 0xe14fa676a6f93f93UL),
  ("lib/guidance.lua", 6187, 0xc8ac8e8d898f6630UL),
  ("lib/destination.lua", 861, 0xfbae1379cb21f1b1UL),
  ("lib/tags.lua", 3226, 0x8df88d1b70acfbdaUL),
]

///|
fn matches_block_profile_module(name : String, bytes : Bytes) -> Bool {
  for (path, length, digest) in block_profile_modules {
    if name == path {
      return matches_block_profile_bytes(bytes, length, digest)
    }
  }
  false
}

///|
fn matches_block_profile_bytes(
  bytes : Bytes,
  length : Int32,
  digest : UInt64,
) -> Bool {
  guard bytes.length() == length else { return false }
  let mut actual = 14695981039346656037UL
  for byte in bytes {
    actual = (actual ^ byte.to_uint64()) * 1099511628211UL
  }
  actual == digest
}

///|
fn LuaScriptingContext::add_obstacle(
  self : Self,
  map : @osm_ext.ObstacleMap,
  id : Int64,
  obstacle : @osm_ext.Obstacle,
) -> Unit {
  match self.block_obstacles {
    Some(output) => output.push((id, obstacle))
    None =>
      map.emplace_osm(@base.to_alias(id.reinterpret_as_uint64()), obstacle)
  }
}

///|
fn LuaScriptingContext::evaluate_node(
  self : Self,
  node : @osmium.Node,
  relations : @osm_ext.ExtractionRelationContainer,
) -> Unit raise {
  if self.has_node_function &&
    (node.tags.size() > 0 || self.properties.call_tagless_node_function) {
    let result = @profile_api.ExtractionNode::{ node: Some(node), }
    self.process_node(node, result, relations)
  }
}

///|
fn LuaScriptingContext::evaluate_way(
  self : Self,
  way : @osmium.Way,
  relations : @osm_ext.ExtractionRelationContainer,
) -> @profile_api.ExtractionWay raise {
  let result = @profile_api.ExtractionWay::new()
  if self.has_way_function {
    self.process_way(way, result, relations)
  }
  result
}

///|
/// Evaluate only the element callbacks. A fork supplies the private Lua heap,
/// including setup values and read-only access to the parent's relation stash.
pub fn Sol2ScriptingEnvironment::block_profile(
  self : Self,
) -> @extractor_main.BlockProfile? raise {
  let context = self.get_context()
  guard context.checked_block_profile && !context.has_relation_function else {
    return None
  }
  let relations = self.shared.relations_stash
  Some(
    @extractor_main.BlockProfile::new(buffer => {
      let ways = []
      let obstacles = []
      context.block_obstacles = Some(obstacles)
      defer {
        context.block_obstacles = None
      }
      for item in buffer.iter() {
        match item {
          Node(node) => context.evaluate_node(node, relations)
          Way(way) => ways.push(context.evaluate_way(way, relations))
          _ => ()
        }
      }
      (ways, obstacles)
    }),
  )
}
