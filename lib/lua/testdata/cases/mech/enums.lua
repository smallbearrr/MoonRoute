local function check(name, condition)
  assert(condition, name)
  print(name)
end
check("enum table", type(mode) == "table")
check("enum integer", math.type(mode.driving) == "integer" and tostring(mode.driving) == "1")
check("enum missing key", obstacle_type["unlisted"] == nil)
check("enum existing key is read-only", not pcall(function() mode.driving = 3 end))
check("enum cannot add a key", not pcall(function() mode.missing = 3 end))
check("enum raw write is rejected", not pcall(rawset, mode, "driving", 4))
check("enum metatable is protected", not pcall(setmetatable, mode, {}))
local count = 0
for _, value in pairs(mode) do assert(math.type(value) == "integer"); count = count + 1 end
check("enum pairs", count == 12)
check("road class", road_priority_class.primary == 4 and road_priority_class.connectivity == 31)
check("other globals", traffic_lights.direction_forward == 1 and item_type.way == 2 and
  obstacle_direction.both == 3 and constants.precision == 1000000 and
  turn_type.turn == 3 and direction_modifier.straight == 4)
