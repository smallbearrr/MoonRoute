package.path = "./mods/?.lua"
local Tags = require("lib/tags")
local way = { values = { ["speed:advisory"] = "25" } }
function way.get_value_by_key(self, key)
  return self.values[key]
end
local forward, backward = Tags.get_forward_backward_by_set(
  way,
  {},
  { "speed", "speed:advisory" }
)
print(forward, backward)
