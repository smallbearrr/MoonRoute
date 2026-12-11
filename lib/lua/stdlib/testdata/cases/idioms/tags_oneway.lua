package.path = "./mods/?.lua"
local Tags = require("lib/tags")
local way = { values = { speed = "50" } }
function way.get_value_by_key(self, key)
  return self.values[key]
end
local forward, backward = Tags.get_forward_backward_by_key(
  way,
  { is_forward_oneway = true },
  "speed"
)
print(forward, backward)
