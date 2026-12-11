package.path = "./mods/?.lua"
local Tags = require("lib/tags")
local way = { values = { ["motorcar:oneway"] = "yes", ["access:vehicle"] = "permissive" } }
function way.get_value_by_key(self, key)
  return self.values[key]
end
print(Tags.get_value_by_postfixed_sequence(way, { "bicycle", "motorcar" }, "oneway"))
print(Tags.get_value_by_prefixed_sequence(way, { "car", "vehicle" }, "access"))
