package.path = assert(os.getenv("LUATEST_PROFILES")) .. "/?.lua;" .. package.path
local functions = require("car")
local profile = functions.setup()

local function emit(obj, keys)
  local output = {}
  for k in keys:gmatch("%S+") do
    local v = obj[k]
    if type(v) == "number" and math.type(v) == "float" then
      v = tostring(v):match("%.0$") and tostring(v) or string.format("%.6g", v)
    end
    output[#output+1] = string.format("%s=%s", k, tostring(v))
  end
  print(table.concat(output, " "))
end

local ways = {
  {highway="motorway", name="A", ref="M1", lanes="3"},
  {highway="motorway_link", lanes="1"},
  {highway="trunk"}, {highway="primary"}, {highway="secondary"}, {highway="tertiary"},
  {highway="residential",name="Home",pronunciation="home"},
  {highway="service",service="alley"}, {highway="service",service="parking_aisle"},
  {highway="unclassified"}, {highway="living_street"}, {highway="track"},
  {highway="path"}, {highway="footway"}, {highway="construction"},
  {highway="primary",access="no"}, {highway="primary",access="private"},
  {highway="primary",access="destination"}, {highway="primary",access="no",motor_vehicle="yes"},
  {highway="primary",vehicle="no",motorcar="yes"},
  {highway="primary",oneway="yes"}, {highway="primary",oneway="-1"},
  {highway="motorway",oneway="no"}, {highway="primary",junction="roundabout"},
  {highway="primary",junction="circular"}, {highway="primary",oneway="reversible"},
  {route="ferry",duration="60"}, {route="ferry",duration="2:30"},
  {route="ferry",duration="1:02:03"}, {route="ferry",duration="bad"},
  {highway="primary",maxspeed="50"}, {highway="primary",maxspeed="25 mph"},
  {highway="primary",maxspeed="none"}, {highway="primary",maxspeed="DE:urban"},
  {highway="primary",["maxspeed:forward"]="30",["maxspeed:backward"]="40"},
  {highway="primary",lanes="4",["lanes:forward"]="2",["lanes:backward"]="2"},
  {highway="primary",lanes="2",["turn:lanes"]="left|through"},
  {highway="primary",surface="gravel"}, {highway="primary",smoothness="bad"},
  {highway="primary",toll="yes"}, {highway="primary",tunnel="yes"},
  {highway="primary",maxheight="1"}, {highway="primary",maxwidth="1"},
  {highway="primary",destination="Center",oneway="yes"},
  {highway="primary",["access:forward"]="no",["access:backward"]="yes"},
  {highway="primary",name="",ref="A;B",exits="1;2"},
  {highway="primary",["maxspeed:advisory"]="15 mph"}, {highway="primary",bridge="movable"},
}

for i,tags in ipairs(ways) do
  local result = new_result_way()
  functions.process_way(profile, new_way(tags), result, new_relations())
  print("way",i)
  emit(result,"forward_speed backward_speed forward_rate backward_rate duration weight name ref forward_ref backward_ref pronunciation destinations exits turn_lanes_forward turn_lanes_backward forward_mode backward_mode highway_turn_classification access_turn_classification roundabout circular is_startpoint forward_restricted backward_restricted is_left_hand_driving")
  emit(result.road_classification,"motorway_class link_class may_be_ignored road_priority_class num_lanes")
  emit(result.forward_classes,"toll tunnel ferry restricted motorway")
  emit(result.backward_classes,"toll tunnel ferry restricted motorway")
end

local nodes = {
  {barrier="gate"}, {barrier="bollard"}, {barrier="bollard",bollard="rising"},
  {barrier="height_restrictor",maxheight="1"}, {barrier="kerb",kerb="lowered"},
  {highway="traffic_signals"}, {highway="traffic_signals",["traffic_signals:direction"]="forward"},
  {highway="stop"}, {highway="stop",stop="minor"}, {highway="give_way"},
  {highway="mini_roundabout"}, {access="no"}, {barrier="lift_gate"}, {highway="unknown"}
}
for i,tags in ipairs(nodes) do
  tags._id = i
  local result = new_result_node()
  functions.process_node(profile,new_node(tags),result,new_relations())
  print("node",i)
  emit(result,"traffic_lights barrier")
  for _,obs in ipairs(obstacle_map:get(i)) do emit(obs,"type direction duration weight") end
end

local turns = {
  {angle=0.0,via=1}, {angle=30.0,via=2}, {angle=90.0,via=3},
  {angle=-90.0,via=4}, {angle=180.0,is_u_turn=true,via=5},
  {angle=0.0,number_of_roads=2,via=6}, {angle=-45.0,via=7},
  {angle=15.0,number_of_roads=2,via=8,source_road={distance=5.0},target_road={distance=50.0}},
  {angle=45.0,via=9,source_speed=10,roads_on_the_right={{speed=60}}},
  {angle=45.0,via=9,source_speed=90}, {angle=60.0,via=10},
  {angle=90.0,via=11,is_left_hand_driving=true},
  {angle=120.0,via=12,target_restricted=true},
  {angle=-120.0,via=13,source_is_roundabout=true},
  {angle=0.0,via=14,number_of_roads=2,target_mode=mode.ferry}
}
for i,fields in ipairs(turns) do
  local turn = new_turn(fields)
  functions.process_turn(profile,turn)
  print("turn",i)
  emit(turn,"angle number_of_roads duration weight is_u_turn has_traffic_light is_left_hand_driving turn_type direction_modifier from via to")
  emit(turn,"source_speed source_mode source_restricted source_is_motorway source_is_link source_is_roundabout source_number_of_lanes source_priority_class source_highway_turn_classification source_access_turn_classification")
  emit(turn,"target_speed target_mode target_restricted target_is_motorway target_is_link target_is_roundabout target_number_of_lanes target_priority_class target_highway_turn_classification target_access_turn_classification")
  local leg_fields = "speed distance priority_class is_restricted is_motorway is_link is_incoming is_outgoing number_of_lanes highway_turn_classification access_turn_classification"
  emit(turn.source_road, leg_fields)
  emit(turn.target_road, leg_fields)
  for _,leg in ipairs(turn.roads_on_the_left) do emit(leg, leg_fields) end
  for _,leg in ipairs(turn.roads_on_the_right) do emit(leg, leg_fields) end
end
local raster_functions = require("rasterbot")
local raster_profile = raster_functions.setup()
local segments = {
  {weight=2.0, duration=3.0, distance=100.0,
   source={lon=0.05, lat=0}, target={lon=0.15, lat=0.03},
   flags={forward=false, backward=true}},
  {weight=4.0, duration=6.0, distance=200.0,
   source={lon=0.20, lat=0.08}, target={lon=0.10, lat=0.09},
   flags={forward=true, backward=true}},
  {weight=6.0, duration=9.0, distance=300.0,
   source={lon=0.0, lat=0.01}, target={lon=0.30},
   flags={backward=true}},
}
for i, sample in ipairs(segments) do
  local segment = new_segment(sample)
  raster_functions.process_segment(raster_profile, segment)
  assert(segment.weight ~= sample.weight and segment.duration ~= sample.duration)
  print("segment",i)
  emit(segment,"weight duration distance")
  emit(segment.source,"lon lat")
  emit(segment.target,"lon lat")
  emit(segment.flags,"forward backward")
end
