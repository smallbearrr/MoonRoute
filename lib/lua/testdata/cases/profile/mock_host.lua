local function enum(names, start)
  local t = {}
  local i = start
  for name in names:gmatch("%S+") do
    t[name] = i
    i = i + 1
  end
  return t
end

mode = {inaccessible=0,driving=1,cycling=2,walking=3,ferry=4,train=5,pushing_bike=6,steps_up=8,steps_down=9,river_up=10,river_down=11,route=12}
road_priority_class = enum("motorway motorway_link trunk trunk_link primary primary_link secondary secondary_link tertiary tertiary_link main_residential side_residential alley parking link_road unclassified bike_path foot_path connectivity", 0)
road_priority_class.foot_path = 18
road_priority_class.connectivity = 31
traffic_lights = {none=0, direction_all=3, direction_forward=1, direction_reverse=2}
obstacle_type = {none=0, barrier=1, traffic_signals=2, stop=4, stop_minor=512, give_way=8, crossing=16, traffic_calming=32, mini_roundabout=64, turning_loop=128, turning_circle=256, gate=1024}
obstacle_direction = enum("none forward backward both", 0)
item_type = enum("node way relation", 1)
constants = {precision=1000000, max_turn_weight=32767}
turn_type = {
  ["invalid"]=0,
  ["new_name"]=1,
  ["continue"]=2,
  ["turn"]=3,
  ["merge"]=4,
  ["on_ramp"]=5,
  ["off_ramp"]=6,
  ["fork"]=7,
  ["end_of_road"]=8,
  ["notification"]=9,
  ["enter_roundabout"]=10,
  ["enter_and_exit_roundabout"]=11,
  ["enter_rotary"]=12,
  ["enter_and_exit_rotary"]=13,
  ["enter_roundabout_intersection"]=14,
  ["enter_and_exit_roundabout_intersection"]=15,
  ["use_lane"]=18,
  ["no_turn"]=17,
  ["suppressed"]=18,
  ["enter_roundabout_at_exit"]=19,
  ["exit_roundabout"]=20,
  ["enter_rotary_at_exit"]=21,
  ["exit_rotary"]=22,
  ["enter_roundabout_intersection_at_exit"]=23,
  ["exit_roundabout_intersection"]=24,
  ["stay_on_roundabout"]=25,
  ["sliproad"]=26,
}
direction_modifier = enum("u_turn sharp_right right slight_right straight slight_left left sharp_left", 0)

function durationIsValid(s)
  return s:match("^%d+$") ~= nil or s:match("^%d+:%d+$") ~= nil or s:match("^%d+:%d+:%d+$") ~= nil
end
function parseDuration(s)
  if not durationIsValid(s) then return 0 end
  local seconds = 0
  for part in s:gmatch("%d+") do seconds = seconds*60 + tonumber(part) end
  return seconds
end
function trimLaneString(s, ...) return s end
function applyAccessTokens(s, ...) return s end
function canonicalizeStringList(s, ...) return s end
function is_true(s) return s == "yes" or s == "true" or s == "1" end
function is_false(s) return s == "no" or s == "false" or s == "0" end

local function fields(initial, supplied)
  local values = {}
  for k,v in pairs(initial) do values[k] = v end
  for k,v in pairs(supplied or {}) do values[k] = v end
  return setmetatable({}, {
    __index = function(_, k) return values[k] end,
    __newindex = function(_, k, v)
      local kind = type(initial[k])
      if kind == "number" then
        if math.type(initial[k]) == "float" then v = v + 0.0 else v = assert(math.tointeger(v)) end
      elseif kind == "boolean" then
        v = not not v
      elseif kind == "string" then
        v = v or ""
      end
      values[k] = v
    end
  })
end

local function object(tags, kind)
  local self = {}
  function self:id() return tags._id or 1 end
  function self:type() return kind end
  function self:version() return 1 end
  function self:get_value_by_key(key, default)
    local s = tags[key]
    if s == nil then s = default end
    if s ~= "" then return s end
  end
  function self:has_key(key) return self:get_value_by_key(key) ~= nil end
  function self:has_tag(key, value) return tags[key] == value end
  function self:has_true_tag(key) return is_true(self:get_value_by_key(key)) end
  function self:has_false_tag(key) return is_false(self:get_value_by_key(key)) end
  function self:get_location_tag(key) return (tags._location or {})[key] end
  function self:is_left_hand_traffic() return self:get_location_tag("left_hand") end
  function self:size() return 2 end
  function self:is_closed() return false end
  function self:get_nodes()
    return {{id=function() return 1 end}, {id=function() return 2 end}}
  end
  return self
end
function new_way(tags) return object(tags, item_type.way) end
function new_node(tags) return object(tags, item_type.node) end
function new_relations()
  return {get_relations=function() return {} end, relation=function() return nil end}
end

function new_result_way()
  local result = fields({
    forward_speed=-1.0, backward_speed=-1.0, forward_rate=-1.0, backward_rate=-1.0,
    duration=-1.0, weight=-1.0,
    name="", forward_ref="", backward_ref="", pronunciation="", destinations="", exits="",
    turn_lanes_forward="", turn_lanes_backward="",
    forward_mode=0, backward_mode=0, highway_turn_classification=0, access_turn_classification=0,
    roundabout=false, circular=false, is_startpoint=true, forward_restricted=false,
    backward_restricted=false, is_left_hand_driving=false,
    road_classification=fields({motorway_class=false,link_class=false,may_be_ignored=false,road_priority_class=31,num_lanes=0}),
    forward_classes={}, backward_classes={}
  })
  return setmetatable({}, {
    __index=function(_,k) if k=="ref" then return result.forward_ref end; return result[k] end,
    __newindex=function(_,k,v)
      if k=="ref" then result.forward_ref=v; result.backward_ref=v else result[k]=v end
    end
  })
end

function new_result_node()
  local result = fields({traffic_lights=0, barrier=false})
  return setmetatable({}, {
    __index=function(_,k) return result[k] end,
    __newindex=function(_,k,v)
      if k=="traffic_lights" then
        if v==true then v=3 elseif v==false or v==nil then v=0 end
      end
      result[k]=v
    end
  })
end

local function leg(values)
  return fields({is_restricted=false, is_motorway=false, is_link=false, is_incoming=false, is_outgoing=true,
    number_of_lanes=0, highway_turn_classification=0, access_turn_classification=0, priority_class=0,
    speed=36, distance=30.0}, values)
end
local function legs(values)
  local result = {}
  for i,v in ipairs(values or {}) do result[i] = leg(v) end
  return result
end
function new_turn(values)
  local turn = fields({
    angle=90.0, number_of_roads=3, is_u_turn=false, has_traffic_light=false, is_left_hand_driving=false,
    source_restricted=false, source_is_motorway=false, source_is_link=false, source_is_roundabout=false,
    target_restricted=false, target_is_motorway=false, target_is_link=false, target_is_roundabout=false,
    source_mode=1, target_mode=1, from=1, via=1, to=1, source_speed=36, target_speed=36,
    source_number_of_lanes=0,target_number_of_lanes=0,source_highway_turn_classification=0,
    source_access_turn_classification=0,target_highway_turn_classification=0,target_access_turn_classification=0,
    source_priority_class=0,target_priority_class=0,turn_type=0,direction_modifier=0,
    duration=0.0,weight=0.0
  }, values)
  turn.source_road = leg(values.source_road)
  turn.target_road = leg(values.target_road)
  turn.roads_on_the_right = legs(values.roads_on_the_right)
  turn.roads_on_the_left = legs(values.roads_on_the_left)
  return turn
end
function new_segment(values)
  values = values or {}
  local function coordinate(input, fallback)
    local point = fields({lon=fallback,lat=fallback},input)
    return {lon=point.lon + 0.0,lat=point.lat + 0.0}
  end
  local segment = fields({distance=100.0,weight=10.0,duration=10.0},values)
  segment.source = coordinate(values.source,0.0)
  segment.target = coordinate(values.target,0.1)
  segment.flags = fields({forward=true,backward=false},values.flags)
  return segment
end

raster = {
  load = function() return 1 end,
  query = function(_, _, lon)
    return {
      datum=math.tointeger(math.modf(lon * 100.0)),
      invalid_data=function() return -9999 end,
    }
  end,
}
raster.interpolate = raster.query

Obstacle = {}
function Obstacle.new(kind, direction, duration, weight)
  return {type=kind,direction=direction or 0,duration=(duration or 0)+0.0,weight=(weight or 0)+0.0}
end
obstacle_map = {entries={}}
function obstacle_map:add(node, obs)
  local id = node:id()
  self.entries[id] = self.entries[id] or {}
  table.insert(self.entries[id], obs)
end
function obstacle_map:get(from, to, kind)
  local entries = self.entries[to or from] or {}
  local result = {}
  for _, obs in ipairs(entries) do
    if obs.type & (kind or 65535) ~= 0 then
      table.insert(result, Obstacle.new(obs.type,obs.direction,obs.duration,obs.weight))
    end
  end
  return result
end
function obstacle_map:any(...) return #self:get(...) > 0 end
