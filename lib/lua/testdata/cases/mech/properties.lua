local function check(name, condition)
  assert(condition, name)
  print(name)
end
local result = new_result_way()
result.forward_speed = 36
check("double accepts integer", tostring(result.forward_speed) == "36.0")
result.backward_speed = 3.5
check("double accepts float", result.backward_speed == 3.5)
check("double rejects string", not pcall(function() result.forward_speed = "36" end))
result.forward_mode = mode.driving
check("int returns integer", tostring(result.forward_mode) == "1")
result.forward_mode = 3.0
check("int accepts integral float", tostring(result.forward_mode) == "3")
check("int rejects fractional float", not pcall(function() result.forward_mode = 3.5 end))
check("int rejects string", not pcall(function() result.forward_mode = "3" end))
result.name = "Ridge"
result.ref = "A"
result.pronunciation = "ridge"
result.destinations = "North"
check("string properties", result.name == "Ridge" and result.forward_ref == "A" and
  result.backward_ref == "A" and result.pronunciation == "ridge" and result.destinations == "North")
result.name = nil
check("string setter handles nil", result.name == "")
check("string setter rejects numbers", not pcall(function() result.name = 5 end))
result.roundabout = 0
check("boolean uses Lua truthiness", result.roundabout == true)
result.roundabout = nil
check("boolean nil is false", result.roundabout == false)
result.roundabout = false
check("boolean false is false", result.roundabout == false)
local road = result.road_classification
road.motorway_class = true
check("nested property is a reference", result.road_classification.motorway_class == true)
check("missing mapping key", result.forward_classes.toll == nil)
result.forward_classes["toll"] = true
result.backward_classes["toll"] = false
check("mapping assignment", result.forward_classes.toll == true and result.backward_classes.toll == false)
local node = new_result_node()
node.traffic_lights = true
node.barrier = true
check("raw boolean setter", node.traffic_lights == traffic_lights.direction_all and node.barrier)
node.traffic_lights = traffic_lights.direction_forward
check("raw integer setter", node.traffic_lights == traffic_lights.direction_forward)
check("raw setter rejects wrong type", not pcall(function() node.traffic_lights = "forward" end))
local turn = new_turn({})
check("readonly numeric kinds", tostring(turn.angle) == "90.0" and tostring(turn.number_of_roads) == "3" and tostring(turn.source_speed) == "36")
check("readonly properties reject writes", not pcall(function() turn.angle = 12 end) and not pcall(function() turn.number_of_roads = 4 end))
local segment = new_segment({})
check("nested coordinate double", ("lon " .. segment.source.lon) == "lon 0.0")
check("readonly coordinate", not pcall(function() segment.source.lon = 4 end))
