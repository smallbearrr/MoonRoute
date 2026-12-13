// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/lua_util.hpp

///|
pub async fn lua_add_script_folder_to_load_path(
  lua_state : @lua.State,
  file_name : String,
) -> Unit {
  let canonical_path = resolve_lua_script_path(file_name)
  let folder = @path.Path(canonical_path).dirname().to_string()
  lua_state.add_script_dir(folder)
}

///|
#cfg(target="native")
async fn resolve_lua_script_path(file_name : String) -> String {
  @fs.realpath(file_name)
}

///|
#cfg(not(target="native"))
async fn resolve_lua_script_path(file_name : String) -> String {
  @sys.fs_realpath(file_name)
}
