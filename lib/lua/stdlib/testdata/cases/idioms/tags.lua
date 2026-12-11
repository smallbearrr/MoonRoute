package.path = "./mods/?.lua"
local Tags = require("lib/tags")
local way = { tags = { speed = "50", ["speed:forward"] = "40" } }
function way.get_value_by_key(self, key)
  return self.tags[key]
end
local forward, backward = Tags.get_forward_backward_by_key(
  way,
  { is_forward_oneway = false, is_reverse_oneway = false },
  "speed"
)
print(forward, backward)
print(Tags.get_value_by_prefixed_sequence(way, { "car", "vehicle" }, "access"))
