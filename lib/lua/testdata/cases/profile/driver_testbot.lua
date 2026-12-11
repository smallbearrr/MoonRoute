package.path = assert(os.getenv("LUATEST_PROFILES")) .. "/?.lua;" .. package.path
local functions = require("testbot")
local profile = functions.setup()
local ways = {
  {highway="primary"}, {highway="secondary"}, {highway="tertiary"}, {highway="steps"},
  {highway="river"}, {highway="motorway"}, {highway="residential"}, {highway="primary",name="Main"},
  {route="ferry",duration="5"}, {route="ferry",duration="1:02:03"},
  {highway="primary",maxspeed="20"}, {highway="primary",maxspeed="0"},
  {highway="primary",["maxspeed:forward"]="15",["maxspeed:backward"]="23"},
  {highway="primary",oneway="-1"}, {highway="primary",oneway="yes"},
  {highway="primary",oneway="false",junction="roundabout"},
  {highway="primary",junction="roundabout"}, {highway="primary",toll="yes"},
}
for i,tags in ipairs(ways) do
  local result = new_result_way()
  functions.process_way(profile,new_way(tags),result)
  print("way", i)
  local output = {}
  for k in ("forward_speed backward_speed forward_rate backward_rate duration weight name ref forward_ref backward_ref pronunciation destinations exits turn_lanes_forward turn_lanes_backward forward_mode backward_mode highway_turn_classification access_turn_classification roundabout circular is_startpoint forward_restricted backward_restricted is_left_hand_driving"):gmatch("%S+") do
    output[#output+1] = string.format("%s=%s",k,tostring(result[k]))
  end
  print(table.concat(output," "))
  local road = result.road_classification
  print("road",road.motorway_class,road.link_class,road.may_be_ignored,road.road_priority_class,road.num_lanes)
  for _,classes in ipairs{result.forward_classes,result.backward_classes} do
    print("classes",classes.motorway,classes.toll,classes.tunnel,classes.ferry,classes.restricted)
  end
end
