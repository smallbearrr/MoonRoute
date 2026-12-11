// MoonRoute infrastructure, no OSRM source.

///|
let corpus_cases : Array[(String, String, String)] = [
  (
    "inline/lua_1.lua",
    (
      #|        functions = require('testbot')
      #|
      #|        functions.process_way = function(profile, way, result)
      #|          for _, node in ipairs(way:get_nodes()) do
      #|            print('node id ' .. node:id())
      #|          end
      #|          result.forward_mode = mode.driving
      #|          result.forward_speed = 1
      #|        end
      #|
      #|        return functions
      #|
    ),
    (
      #|node id 1
      #|node id 2
      #|
    ),
  ),
  (
    "inline/lua_2.lua",
    (
      #|        functions = require('testbot')
      #|
      #|        functions.process_way = function(profile, way, result, relations)
      #|           print(way:get_location_tag('driving_side'))
      #|        end
      #|
      #|        return functions
      #|
    ),
    (
      #|
    ),
  ),
  (
    "inline/lua_3.lua",
    (
      #|        functions = require('testbot')
      #|
      #|        functions.process_way = function(profile, way, result, relations)
      #|           for _, key in ipairs({'answer', 'boolean', 'object', 'array'}) do
      #|             print (key .. ' ' .. tostring(way:get_location_tag(key)))
      #|           end
      #|           result.forward_mode = mode.driving
      #|           result.forward_speed = 1
      #|        end
      #|
      #|        return functions
      #|
    ),
    (
      #|answer 42
      #|boolean true
      #|array nil
      #|object nil
      #|
    ),
  ),
  (
    "inline/lua_4.lua",
    (
      #|        functions = require('testbot')
      #|
      #|        functions.process_way = function(profile, way, result, relations)
      #|           print('ISO3166-1 ' .. (way:get_location_tag('ISO3166-1') or 'none'))
      #|           print('answer ' .. (way:get_location_tag('answer') or 'none'))
      #|           result.forward_mode = mode.driving
      #|           result.forward_speed = 1
      #|        end
      #|
      #|        return functions
      #|
    ),
    (
      #|ISO3166-1 HK
      #|ISO3166-1 none
      #|answer 42
      #|
    ),
  ),
  (
    "inline/lua_5.lua",
    (
      #|        functions = require('testbot')
      #|
      #|        functions.process_node = function(profile, node, result, relations)
      #|           print ('node ' .. tostring(node:get_location_tag('answer')))
      #|        end
      #|
      #|        functions.process_way = function(profile, way, result, relations)
      #|           print ('way ' .. tostring(way:get_location_tag('answer')))
      #|           result.forward_mode = mode.driving
      #|           result.forward_speed = 1
      #|        end
      #|
      #|        return functions
      #|
    ),
    (
      #|node 42
      #|way 42
      #|
    ),
  ),
  (
    "inline/lua_6.lua",
    (
      #|        functions = require('testbot')
      #|
      #|        functions.process_segment = function (profile, segment)
      #|            print('segment forward ' .. tostring(segment.flags.forward) .. ' backward ' .. tostring(segment.flags.backward))
      #|        end
      #|
      #|        return functions
      #|
    ),
    (
      #|segment forward true backward false
      #|
    ),
  ),
  (
    "inline/turn_function_1.lua",
    (
      #|        functions = require('car')
      #|
      #|        function test_setup()
      #|          profile = functions.setup()
      #|          profile.highway_turn_classification = {
      #|              ['motorway'] = 4,
      #|              ['motorway_link'] = 4,
      #|              ['trunk'] = 4,
      #|              ['trunk_link'] = 4,
      #|              ['primary'] = 4,
      #|              ['primary_link'] = 4,
      #|              ['secondary'] = 3,
      #|              ['secondary_link'] = 3,
      #|              ['tertiary'] = 2,
      #|              ['tertiary_link'] = 2,
      #|              ['residential'] = 1,
      #|              ['living_street'] = 1,
      #|          }
      #|
      #|          profile.access_turn_classification = {
      #|              ['discouraged'] = 1;
      #|              ['permissive'] = 1;
      #|              ['private'] = 1;
      #|              ['customers'] = 1;
      #|              ['dismount'] = 1;
      #|          }
      #|          return profile
      #|        end
      #|
      #|        function turn_leg_string (leg)
      #|          return 'speed: ' .. tostring(leg.speed)
      #|             .. ', is_incoming: ' .. tostring(leg.is_incoming)
      #|             .. ', is_outgoing: ' .. tostring(leg.is_outgoing)
      #|             .. ', highway_turn_classification: ' .. tostring(leg.highway_turn_classification)
      #|             .. ', access_turn_classification: ' .. tostring(leg.access_turn_classification)
      #|             .. ', priority_class: ' .. tostring(leg.priority_class)
      #|        end
      #|
      #|        function print_turn (profile, turn)
      #|          print ('source_restricted ' .. string.format("%s", tostring(turn.source_restricted)))
      #|          print ('source_is_motorway ' .. string.format("%s", tostring(turn.source_is_motorway)))
      #|          print ('source_is_link ' .. string.format("%s", tostring(turn.source_is_link)))
      #|          print ('source_number_of_lanes ' .. string.format("%s", tostring(turn.source_number_of_lanes)))
      #|          print ('source_highway_turn_classification ' .. string.format("%s", tostring(turn.source_highway_turn_classification)))
      #|          print ('source_access_turn_classification ' .. string.format("%s", tostring(turn.source_access_turn_classification)))
      #|          print ('source_speed ' .. string.format("%s", tostring(turn.source_speed)))
      #|          print ('source_priority_class ' .. string.format("%s", tostring(turn.source_priority_class)))
      #|          print ('source_mode ' .. string.format("%s", tostring(turn.source_mode)))
      #|
      #|          print ('target_restricted ' .. string.format("%s", tostring(turn.target_restricted)))
      #|          print ('target_is_motorway ' .. string.format("%s", tostring(turn.target_is_motorway)))
      #|          print ('target_is_link ' .. string.format("%s", tostring(turn.target_is_link)))
      #|          print ('target_number_of_lanes ' .. string.format("%s", tostring(turn.target_number_of_lanes)))
      #|          print ('target_highway_turn_classification ' .. string.format("%s", tostring(turn.target_highway_turn_classification)))
      #|          print ('target_access_turn_classification ' .. string.format("%s", tostring(turn.target_access_turn_classification)))
      #|          print ('target_speed ' .. string.format("%s", tostring(turn.target_speed)))
      #|          print ('target_priority_class ' .. string.format("%s", tostring(turn.target_priority_class)))
      #|          print ('target_mode ' .. string.format("%s", tostring(turn.target_mode)))
      #|
      #|          print ('number_of_roads ' .. string.format("%s", tostring(turn.number_of_roads)))
      #|          if not turn.is_u_turn then
      #|          for roadCount, road in ipairs(turn.roads_on_the_right) do
      #|              print('roads_on_the_right [' .. tostring(roadCount) .. '] ' .. turn_leg_string(road))
      #|            end
      #|
      #|            for roadCount, road in ipairs(turn.roads_on_the_left) do
      #|              print('roads_on_the_left [' .. tostring(roadCount) .. '] ' .. turn_leg_string(road))
      #|            end
      #|          end
      #|        end
      #|
      #|        return {
      #|            setup = test_setup,
      #|            process_way = functions.process_way,
      #|            process_node = functions.process_node,
      #|            process_turn = print_turn
      #|        }
      #|
    ),
    (
      #|source_is_motorway true
      #|target_is_motorway true
      #|source_is_link false
      #|source_priority_class 0
      #|target_is_link false
      #|target_priority_class 0
      #|
      #|source_is_motorway true
      #|source_is_link false
      #|source_number_of_lanes 3
      #|target_is_motorway false
      #|target_is_link true
      #|target_number_of_lanes 0
      #|number_of_roads 2
      #|
      #|number_of_roads 3
      #|source_priority_class 4
      #|target_priority_class 0
      #|roads_on_the_left [1] speed: 36, is_incoming: false, is_outgoing: true, highway_turn_classification: 1, access_turn_classification: 0
      #|
      #|number_of_roads 3
      #|source_priority_class 4
      #|target_priority_class 10
      #|roads_on_the_right [1] speed: 36, is_incoming: false, is_outgoing: true, highway_turn_classification: 4, access_turn_classification: 0
      #|
      #|number_of_roads 3
      #|roads_on_the_right [1] speed: 36, is_incoming: true, is_outgoing: false, highway_turn_classification: 3, access_turn_classification: 0
      #|
      #|number_of_roads 3
      #|roads_on_the_left [1] speed: 36, is_incoming: true, is_outgoing: false, highway_turn_classification: 0, access_turn_classification: 1
      #|
      #|roads_on_the_left [1] speed: 36, is_incoming: true, is_outgoing: true, highway_turn_classification: 4, access_turn_classification: 0, priority_class: 3
      #|roads_on_the_right [1] speed: 36, is_incoming: true, is_outgoing: true, highway_turn_classification: 4, access_turn_classification: 0, priority_class: 4
      #|
    ),
  ),
  (
    "inline/version0_1.lua",
    (
      #|        api_version = 0
      #|        -- set profile properties
      #|        properties.u_turn_penalty                  = 20
      #|        properties.traffic_signal_penalty          = 2
      #|        properties.max_speed_for_map_matching      = 180/3.6
      #|        properties.use_turn_restrictions           = true
      #|        properties.continue_straight_at_waypoint   = true
      #|        properties.left_hand_driving               = false
      #|        properties.weight_name                     = 'duration'
      #|        function node_function (node, result)
      #|          print ('node_function ' .. node:id())
      #|        end
      #|        function way_function(way, result)
      #|          result.name = way:get_value_by_key('name')
      #|          result.forward_mode = mode.driving
      #|          result.backward_mode = mode.driving
      #|          result.forward_speed = 36
      #|          result.backward_speed = 36
      #|          print ('way_function ' .. way:id() .. ' ' .. result.name)
      #|        end
      #|        function turn_function (angle)
      #|          print('turn_function ' .. angle)
      #|          return angle == 0 and 0 or 42
      #|        end
      #|        function segment_function (source, target, distance, weight)
      #|            print ('segment_function ' .. source.lon .. ' ' .. source.lat)
      #|        end
      #|
    ),
    (
      #|node_function
      #|way_function
      #|turn_function
      #|segment_function
      #|
    ),
  ),
  (
    "inline/version0_2.lua",
    (
      #|        -- set profile properties
      #|        properties.u_turn_penalty                  = 20
      #|        properties.traffic_signal_penalty          = 2
      #|        properties.max_speed_for_map_matching      = 180/3.6
      #|        properties.use_turn_restrictions           = true
      #|        properties.continue_straight_at_waypoint   = true
      #|        properties.left_hand_driving               = false
      #|        properties.weight_name                     = 'duration'
      #|        function node_function (node, result)
      #|          print ('node_function ' .. node:id())
      #|        end
      #|        function way_function(way, result)
      #|          result.name = way:get_value_by_key('name')
      #|          result.forward_mode = mode.driving
      #|          result.backward_mode = mode.driving
      #|          result.forward_speed = 36
      #|          result.backward_speed = 36
      #|          print ('way_function ' .. way:id() .. ' ' .. result.name)
      #|        end
      #|        function turn_function (angle)
      #|          print('turn_function ' .. angle)
      #|          return angle == 0 and 0 or 42
      #|        end
      #|        function segment_function (source, target, distance, weight)
      #|            print ('segment_function ' .. source.lon .. ' ' .. source.lat)
      #|        end
      #|
    ),
    (
      #|node_function
      #|way_function
      #|turn_function
      #|segment_function
      #|
    ),
  ),
  (
    "inline/version1_1.lua",
    (
      #|          api_version = 1
      #|
      #|          -- set profile properties
      #|          properties.max_speed_for_map_matching      = 180/3.6
      #|          properties.use_turn_restrictions           = true
      #|          properties.continue_straight_at_waypoint   = true
      #|          properties.weight_name                     = 'test_version1'
      #|          properties.weight_precision                = 2
      #|
      #|          assert(properties.max_turn_weight == 327.67)
      #|
      #|          function node_function (node, result)
      #|            print(node, result)
      #|            print ('node_function ' .. node:id())
      #|          end
      #|
      #|          function way_function(way, result)
      #|            result.name = way:get_value_by_key('name')
      #|            result.weight = 10
      #|            result.forward_mode = mode.driving
      #|            result.backward_mode = mode.driving
      #|            result.forward_speed = 36
      #|            result.backward_speed = 36
      #|            print ('way_function ' .. way:id() .. ' ' .. result.name)
      #|          end
      #|
      #|          function turn_function (turn)
      #|            print('turn_function', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
      #|            turn.weight = turn.angle == 0 and 0 or 4.2
      #|            turn.duration = turn.weight
      #|          end
      #|
      #|          function segment_function (segment)
      #|              print ('segment_function ' .. segment.source.lon .. ' ' .. segment.source.lat)
      #|          end
      #|
    ),
    (
      #|node_function
      #|way_function
      #|turn_function
      #|segment_function
      #|
    ),
  ),
  (
    "inline/version1_2.lua",
    (
      #|          api_version = 1
      #|
      #|          -- set profile properties
      #|          properties.max_speed_for_map_matching      = 180/3.6
      #|          properties.use_turn_restrictions           = true
      #|          properties.continue_straight_at_waypoint   = true
      #|          properties.weight_name                     = 'test_version1'
      #|          properties.weight_precision                = 2
      #|
      #|          assert(properties.max_turn_weight == 327.67)
      #|
      #|          function node_function (node, result)
      #|            print(node, result)
      #|            print ('node_function ' .. node:id())
      #|          end
      #|
      #|          function way_function(way, result)
      #|            result.name = way:get_value_by_key('name')
      #|            result.weight = 10
      #|            result.forward_mode = mode.driving
      #|            result.backward_mode = mode.driving
      #|            result.forward_speed = 36
      #|            result.backward_speed = 36
      #|            print ('way_function ' .. way:id() .. ' ' .. result.name)
      #|          end
      #|
      #|          function turn_function (turn)
      #|            print('turn_function', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
      #|            turn.weight = turn.angle == 0 and 0 or 4.2
      #|            turn.duration = turn.weight
      #|          end
      #|
      #|          function segment_function (segment)
      #|              print ('segment_function ' .. segment.source.lon .. ' ' .. segment.source.lat)
      #|          end
      #|
    ),
    (
      #|node_function
      #|way_function
      #|turn_function
      #|segment_function
      #|
    ),
  ),
  (
    "inline/version1_3.lua",
    (
      #|        api_version = 1
      #|
      #|        properties.force_split_edges = true
      #|
      #|        function source_function()
      #|          local path = os.getenv('OSRM_RASTER_SOURCE')
      #|          if not path then
      #|            path = 'rastersource.asc'
      #|          end
      #|          raster_source = sources:load(
      #|            path,
      #|            0,    -- lon_min
      #|            0.1,  -- lon_max
      #|            0,    -- lat_min
      #|            0.1,  -- lat_max
      #|            5,    -- nrows
      #|            4     -- ncols
      #|          )
      #|        end
      #|
      #|        function way_function (way, result)
      #|          result.name = way:get_value_by_key('name')
      #|          result.forward_mode = mode.cycling
      #|          result.backward_mode = mode.cycling
      #|          result.forward_speed = 15
      #|          result.backward_speed = 15
      #|        end
      #|
      #|        function segment_function (segment)
      #|          local sourceData = sources:query(raster_source, segment.source.lon, segment.source.lat)
      #|          local targetData = sources:query(raster_source, segment.target.lon, segment.target.lat)
      #|          io.write('evaluating segment: ' .. sourceData.datum .. ' ' .. targetData.datum .. '\n')
      #|          local invalid = sourceData.invalid_data()
      #|          local scaled_weight = segment.weight
      #|          local scaled_duration = segment.duration
      #|
      #|          if sourceData.datum ~= invalid and targetData.datum ~= invalid then
      #|            local slope = (targetData.datum - sourceData.datum) / segment.distance
      #|            scaled_weight = scaled_weight / (1.0 - (slope * 5.0))
      #|            scaled_duration = scaled_duration / (1.0 - (slope * 5.0))
      #|            io.write('   slope: ' .. slope .. '\n')
      #|            io.write('   was weight: ' .. segment.weight .. '\n')
      #|            io.write('   new weight: ' .. scaled_weight .. '\n')
      #|            io.write('   was duration: ' .. segment.duration .. '\n')
      #|            io.write('   new duration: ' .. scaled_duration .. '\n')
      #|          end
      #|
      #|          segment.weight = scaled_weight
      #|          segment.duration = scaled_duration
      #|        end
      #|
    ),
    (
      #|evaluating segment: 0 10
      #|   slope: 0.1
      #|   was weight: 10.0
      #|   new weight: 20.0
      #|   was duration: 10.0
      #|   new duration: 20.0
      #|
    ),
  ),
  (
    "inline/version2_1.lua",
    (
      #|            api_version = 2
      #|
      #|            Set = require('lib/set')
      #|            Sequence = require('lib/sequence')
      #|            Handlers = require("lib/way_handlers")
      #|            find_access_tag = require("lib/access").find_access_tag
      #|            limit = require("lib/maxspeed").limit
      #|
      #|
      #|            function setup()
      #|              return {
      #|                properties = {
      #|                  max_speed_for_map_matching      = 180/3.6,
      #|                  use_turn_restrictions           = true,
      #|                  continue_straight_at_waypoint   = true,
      #|                  weight_name                     = 'test_version2',
      #|                  weight_precision                = 2
      #|                }
      #|              }
      #|            end
      #|
      #|            function process_node(profile, node, result)
      #|              print ('process_node ' .. node:id())
      #|            end
      #|
      #|            function process_way(profile, way, result)
      #|              result.name = way:get_value_by_key('name')
      #|              result.weight = 10
      #|              result.forward_mode = mode.driving
      #|              result.backward_mode = mode.driving
      #|              result.forward_speed = 36
      #|              result.backward_speed = 36
      #|              print ('process_way ' .. way:id() .. ' ' .. result.name)
      #|            end
      #|
      #|            function process_turn (profile, turn)
      #|              print('process_turn', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
      #|              turn.weight = turn.angle == 0 and 0 or 4.2
      #|              turn.duration = turn.weight
      #|            end
      #|
      #|            function process_segment (profile, segment)
      #|                print ('process_segment ' .. segment.source.lon .. ' ' .. segment.source.lat)
      #|            end
      #|
      #|            return {
      #|              setup = setup,
      #|              process_node = process_node,
      #|              process_way = process_way,
      #|              process_segment = process_segment,
      #|              process_turn = process_turn
      #|            }
      #|
    ),
    (
      #|process_node
      #|process_way
      #|process_turn
      #|process_segment
      #|
    ),
  ),
  (
    "inline/version3_1.lua",
    (
      #|            api_version = 3
      #|
      #|            Set = require('lib/set')
      #|            Sequence = require('lib/sequence')
      #|            Handlers = require("lib/way_handlers")
      #|            find_access_tag = require("lib/access").find_access_tag
      #|            limit = require("lib/maxspeed").limit
      #|
      #|            function setup()
      #|              return {
      #|                properties = {
      #|                  max_speed_for_map_matching      = 180/3.6,
      #|                  use_turn_restrictions           = true,
      #|                  continue_straight_at_waypoint   = true,
      #|                  weight_name                     = 'test_version2',
      #|                  weight_precision                = 2
      #|                },
      #|                relation_types = Sequence { "route" }
      #|              }
      #|            end
      #|
      #|            function process_node(profile, node, result, relations)
      #|              print ('process_node ' .. node:id())
      #|            end
      #|
      #|            function process_way(profile, way, result, relations)
      #|              result.name = way:get_value_by_key('name')
      #|              result.weight = 10
      #|              result.forward_mode = mode.driving
      #|              result.backward_mode = mode.driving
      #|              result.forward_speed = 36
      #|              result.backward_speed = 36
      #|
      #|              local rel_id_list = relations:get_relations(way)
      #|              for i, rel_id in ipairs(rel_id_list) do
      #|                local rel = relations:relation(rel_id)
      #|                local role = rel:get_role(way)
      #|                print('role_' .. role)
      #|              end
      #|              print ('process_way ' .. way:id() .. ' ' .. result.name)
      #|            end
      #|
      #|            function process_turn (profile, turn)
      #|              print('process_turn', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
      #|              turn.weight = turn.angle == 0 and 0 or 4.2
      #|              turn.duration = turn.weight
      #|            end
      #|
      #|            function process_segment (profile, segment)
      #|                print ('process_segment ' .. segment.source.lon .. ' ' .. segment.source.lat)
      #|            end
      #|
      #|            return {
      #|              setup = setup,
      #|              process_node = process_node,
      #|              process_way = process_way,
      #|              process_relation = process_relation,
      #|              process_segment = process_segment,
      #|              process_turn = process_turn
      #|            }
      #|
    ),
    (
      #|process_node
      #|process_way
      #|process_turn
      #|process_segment
      #|role_north
      #|
    ),
  ),
  (
    "mech/calls.lua",
    (
      #|local function check(name, condition)
      #|  assert(condition, name)
      #|  print(name)
      #|end
      #|local input = new_node({})
      #|local copy = input
      #|check("userdata equality", input == copy and input ~= new_node({}))
      #|check("userdata tostring", tostring(input):match("^Node: 0x%x+$") ~= nil)
      #|local id = raster:load("grid",0,1,0,1,4,4)
      #|local sample = raster:query(id,0.25,0)
      #|check("raster datum", sample.datum == 25)
      #|check("raster static dot call", sample.invalid_data() == RasterDatum.invalid_data())
      #|local next_sample = sources:interpolate(id,0.5,0)
      #|check("raster interpolate", next_sample.datum == 50)
      #|local ok, err = pcall(function() return input:has_key(42) end)
      #|check("host method errors caught by Lua", not ok and err == "bad argument #1 to 'has_key' (string expected, got number)")
      #|check("global properties", type(properties) == "userdata")
      #|properties.weight_precision = 2
      #|check("profile max weight", properties.max_turn_weight == 327.67)
      #|
    ),
    (
      #|userdata equality
      #|userdata tostring
      #|raster datum
      #|raster static dot call
      #|raster interpolate
      #|host method errors caught by Lua
      #|global properties
      #|profile max weight
      #|
    ),
  ),
  (
    "mech/containers.lua",
    (
      #|local function check(name, condition)
      #|  assert(condition, name)
      #|  print(name)
      #|end
      #|local turn = new_turn({roads_on_the_right={{speed=36},{speed=50}},roads_on_the_left={{speed=12}}})
      #|local right = turn.roads_on_the_right
      #|check("sequence userdata", type(right) == "userdata")
      #|check("sequence length", #right == 2 and #turn.roads_on_the_left == 1)
      #|check("sequence index", right[1].speed == 36 and right[2.0].speed == 50)
      #|check("sequence index outside bounds", right[0] == nil and right[3] == nil and right[1.5] == nil and right["1"] == nil)
      #|check("sequence index write error", not pcall(function() right[1] = 42 end))
      #|local sum = 0
      #|for i, leg in ipairs(right) do sum = sum+i*leg.speed end
      #|check("sequence ipairs", sum == 136)
      #|sum = 0
      #|for i, leg in pairs(right) do sum = sum+i*leg.speed end
      #|check("sequence pairs", sum == 136)
      #|check("readonly sequence element fields", not pcall(function() right[1].speed = 1 end))
      #|local labels = vector.new()
      #|labels:Add("one")
      #|labels:Add("two")
      #|check("vector add", #labels == 2 and labels[1] == "one" and labels[2] == "two")
      #|local a = Obstacle.new(obstacle_type.stop)
      #|local b = Obstacle.new(obstacle_type.give_way,obstacle_direction.forward)
      #|local c = Obstacle.new(obstacle_type.gate,obstacle_direction.both,2,3.5)
      #|check("constructor one argument", a.type == obstacle_type.stop and a.direction == obstacle_direction.none)
      #|check("constructor two arguments", b.type == obstacle_type.give_way and b.direction == obstacle_direction.forward)
      #|check("constructor four arguments", tostring(c.duration) == "2.0" and c.weight == 3.5)
      #|check("constructor no match", not pcall(Obstacle.new, obstacle_type.gate, obstacle_direction.both, 2))
      #|local node = new_node({_id=42})
      #|obstacle_map:add(node,a)
      #|obstacle_map:add(node,c)
      #|check("map get one argument", #obstacle_map:get(42) == 2)
      #|check("map get two arguments", #obstacle_map:get(41,42) == 2)
      #|check("map get type argument", obstacle_map:get(41,42,obstacle_type.gate)[1].type == obstacle_type.gate)
      #|check("map any", obstacle_map:any(42) and obstacle_map:any(41,42) and not obstacle_map:any(41,42,obstacle_type.give_way))
      #|check("obstacle returned by value", obstacle_map:get(42)[1] ~= a)
      #|check("readonly obstacle", not pcall(function() a.duration = 5 end))
      #|
    ),
    (
      #|sequence userdata
      #|sequence length
      #|sequence index
      #|sequence index outside bounds
      #|sequence index write error
      #|sequence ipairs
      #|sequence pairs
      #|readonly sequence element fields
      #|vector add
      #|constructor one argument
      #|constructor two arguments
      #|constructor four arguments
      #|constructor no match
      #|map get one argument
      #|map get two arguments
      #|map get type argument
      #|map any
      #|obstacle returned by value
      #|readonly obstacle
      #|
    ),
  ),
  (
    "mech/enums.lua",
    (
      #|local function check(name, condition)
      #|  assert(condition, name)
      #|  print(name)
      #|end
      #|check("enum table", type(mode) == "table")
      #|check("enum integer", math.type(mode.driving) == "integer" and tostring(mode.driving) == "1")
      #|check("enum missing key", obstacle_type["unlisted"] == nil)
      #|check("enum existing key is read-only", not pcall(function() mode.driving = 3 end))
      #|check("enum cannot add a key", not pcall(function() mode.missing = 3 end))
      #|check("enum raw write is rejected", not pcall(rawset, mode, "driving", 4))
      #|check("enum metatable is protected", not pcall(setmetatable, mode, {}))
      #|local count = 0
      #|for _, value in pairs(mode) do assert(math.type(value) == "integer"); count = count + 1 end
      #|check("enum pairs", count == 12)
      #|check("road class", road_priority_class.primary == 4 and road_priority_class.connectivity == 31)
      #|check("other globals", traffic_lights.direction_forward == 1 and item_type.way == 2 and
      #|  obstacle_direction.both == 3 and constants.precision == 1000000 and
      #|  turn_type.turn == 3 and direction_modifier.straight == 4)
      #|
    ),
    (
      #|enum table
      #|enum integer
      #|enum missing key
      #|enum existing key is read-only
      #|enum cannot add a key
      #|enum raw write is rejected
      #|enum metatable is protected
      #|enum pairs
      #|road class
      #|other globals
      #|
    ),
  ),
  (
    "mech/functions.lua",
    (
      #|local function check(name, condition)
      #|  assert(condition, name)
      #|  print(name)
      #|end
      #|check("duration digits", durationIsValid("42") and parseDuration("42") == 42)
      #|check("duration minutes", durationIsValid("1:02") and parseDuration("1:02") == 62)
      #|check("duration hours", durationIsValid("2:03:04") and parseDuration("2:03:04") == 7384)
      #|check("duration invalid", not durationIsValid("1:") and not durationIsValid("1:2:3:4") and parseDuration("x") == 0)
      #|check("duration integer", math.type(parseDuration("0")) == "integer")
      #|check("lane stub", trimLaneString("left|through", 1, 2) == "left|through")
      #|check("access stub", applyAccessTokens("yes|no", {yes=true}) == "yes|no")
      #|check("string list stub", canonicalizeStringList("b;a", ";") == "b;a")
      #|check("true tag", is_true("1") and is_true("yes") and is_true("true") and not is_true("True"))
      #|check("false tag", is_false("0") and is_false("no") and is_false("false") and not is_false("False"))
      #|local ok, err = pcall(parseDuration, false)
      #|check("bad argument gives function name and type", not ok and err == "bad argument #1 to 'parseDuration' (string expected, got boolean)")
      #|
    ),
    (
      #|duration digits
      #|duration minutes
      #|duration hours
      #|duration invalid
      #|duration integer
      #|lane stub
      #|access stub
      #|string list stub
      #|true tag
      #|false tag
      #|bad argument gives function name and type
      #|
    ),
  ),
  (
    "mech/objects.lua",
    (
      #|local function check(name, condition)
      #|  assert(condition, name)
      #|  print(name)
      #|end
      #|local way = new_way({_id=19, name="Ridge", marked="yes", access="no", empty="", _location={answer=42}})
      #|local node = new_node({_id=20})
      #|local relation = new_relation({_id=21})
      #|check("base ID methods", way:id() == 19 and node:id() == 20 and relation:id() == 21)
      #|check("base method type", node:type() == item_type.node and way:type() == item_type.way and relation:type() == item_type.relation)
      #|check("base version method", way:version() == 1)
      #|check("base tag methods", way:has_key("name") and way:has_tag("name","Ridge") and way:has_true_tag("marked") and way:has_false_tag("access"))
      #|check("one argument overload", way:get_value_by_key("name") == "Ridge")
      #|check("two argument overload", way:get_value_by_key("missing","fallback") == "fallback")
      #|check("missing and empty tag", way:get_value_by_key("missing") == nil and way:get_value_by_key("empty") == nil)
      #|check("overload preserves empty tag and empty default", way:get_value_by_key("empty","fallback") == nil and way:get_value_by_key("missing","") == nil)
      #|local ok, err = pcall(function() return way:get_value_by_key(4) end)
      #|check("overload type error", not ok and err:find("no matching overload",1,true) ~= nil)
      #|ok, err = pcall(function() return way:get_value_by_key() end)
      #|check("overload count error", not ok and err:find("(string)",1,true) ~= nil)
      #|ok, err = pcall(function() return way.get_value_by_key("name") end)
      #|check("dot call without self", not ok and err:find("bad self",1,true) ~= nil)
      #|check("explicit receiver", way.get_value_by_key(node,"name","ok") == "ok")
      #|check("missing member", way.missing == nil)
      #|check("write missing member", not pcall(function() way.missing = 2 end))
      #|check("way location lookup", way:get_location_tag("answer") == 42)
      #|check("node location missing", node:get_location_tag("answer") == nil)
      #|check("location returned by value", node:location() ~= node:location() and node:location():valid())
      #|local nodes = way:get_nodes()
      #|check("ordinary array of node references", type(nodes) == "table" and #nodes == 2 and nodes[1]:id() == 1 and nodes[2]:id() == 2)
      #|local relations = new_relations(true)
      #|local stored = relations:relation(relations:get_relations(way)[1])
      #|check("relation overload for base object", stored:id() == 7 and stored:get_role(way) == "north")
      #|check("relation overload for stored object", #relations:get_relations(stored) == 0 and relations:relation(999) == nil)
      #|check("relation member", stored:get_members()[1].role == "north" and relation:get_members()[1].type == item_type.way)
      #|
    ),
    (
      #|base ID methods
      #|base method type
      #|base version method
      #|base tag methods
      #|one argument overload
      #|two argument overload
      #|missing and empty tag
      #|overload preserves empty tag and empty default
      #|overload type error
      #|overload count error
      #|dot call without self
      #|explicit receiver
      #|missing member
      #|write missing member
      #|way location lookup
      #|node location missing
      #|location returned by value
      #|ordinary array of node references
      #|relation overload for base object
      #|relation overload for stored object
      #|relation member
      #|
    ),
  ),
  (
    "mech/properties.lua",
    (
      #|local function check(name, condition)
      #|  assert(condition, name)
      #|  print(name)
      #|end
      #|local result = new_result_way()
      #|result.forward_speed = 36
      #|check("double accepts integer", tostring(result.forward_speed) == "36.0")
      #|result.backward_speed = 3.5
      #|check("double accepts float", result.backward_speed == 3.5)
      #|check("double rejects string", not pcall(function() result.forward_speed = "36" end))
      #|result.forward_mode = mode.driving
      #|check("int returns integer", tostring(result.forward_mode) == "1")
      #|result.forward_mode = 3.0
      #|check("int accepts integral float", tostring(result.forward_mode) == "3")
      #|check("int rejects fractional float", not pcall(function() result.forward_mode = 3.5 end))
      #|check("int rejects string", not pcall(function() result.forward_mode = "3" end))
      #|result.name = "Ridge"
      #|result.ref = "A"
      #|result.pronunciation = "ridge"
      #|result.destinations = "North"
      #|check("string properties", result.name == "Ridge" and result.forward_ref == "A" and
      #|  result.backward_ref == "A" and result.pronunciation == "ridge" and result.destinations == "North")
      #|result.name = nil
      #|check("string setter handles nil", result.name == "")
      #|check("string setter rejects numbers", not pcall(function() result.name = 5 end))
      #|result.roundabout = 0
      #|check("boolean uses Lua truthiness", result.roundabout == true)
      #|result.roundabout = nil
      #|check("boolean nil is false", result.roundabout == false)
      #|result.roundabout = false
      #|check("boolean false is false", result.roundabout == false)
      #|local road = result.road_classification
      #|road.motorway_class = true
      #|check("nested property is a reference", result.road_classification.motorway_class == true)
      #|check("missing mapping key", result.forward_classes.toll == nil)
      #|result.forward_classes["toll"] = true
      #|result.backward_classes["toll"] = false
      #|check("mapping assignment", result.forward_classes.toll == true and result.backward_classes.toll == false)
      #|local node = new_result_node()
      #|node.traffic_lights = true
      #|node.barrier = true
      #|check("raw boolean setter", node.traffic_lights == traffic_lights.direction_all and node.barrier)
      #|node.traffic_lights = traffic_lights.direction_forward
      #|check("raw integer setter", node.traffic_lights == traffic_lights.direction_forward)
      #|check("raw setter rejects wrong type", not pcall(function() node.traffic_lights = "forward" end))
      #|local turn = new_turn({})
      #|check("readonly numeric kinds", tostring(turn.angle) == "90.0" and tostring(turn.number_of_roads) == "3" and tostring(turn.source_speed) == "36")
      #|check("readonly properties reject writes", not pcall(function() turn.angle = 12 end) and not pcall(function() turn.number_of_roads = 4 end))
      #|local segment = new_segment({})
      #|check("nested coordinate double", ("lon " .. segment.source.lon) == "lon 0.0")
      #|check("readonly coordinate", not pcall(function() segment.source.lon = 4 end))
      #|
    ),
    (
      #|double accepts integer
      #|double accepts float
      #|double rejects string
      #|int returns integer
      #|int accepts integral float
      #|int rejects fractional float
      #|int rejects string
      #|string properties
      #|string setter handles nil
      #|string setter rejects numbers
      #|boolean uses Lua truthiness
      #|boolean nil is false
      #|boolean false is false
      #|nested property is a reference
      #|missing mapping key
      #|mapping assignment
      #|raw boolean setter
      #|raw integer setter
      #|raw setter rejects wrong type
      #|readonly numeric kinds
      #|readonly properties reject writes
      #|nested coordinate double
      #|readonly coordinate
      #|
    ),
  ),
  (
    "profile/driver_car.lua",
    (
      #|package.path = assert(os.getenv("LUATEST_PROFILES")) .. "/?.lua;" .. package.path
      #|local functions = require("car")
      #|local profile = functions.setup()
      #|
      #|local function emit(obj, keys)
      #|  local output = {}
      #|  for k in keys:gmatch("%S+") do
      #|    local v = obj[k]
      #|    if type(v) == "number" and math.type(v) == "float" then
      #|      v = tostring(v):match("%.0$") and tostring(v) or string.format("%.6g", v)
      #|    end
      #|    output[#output+1] = string.format("%s=%s", k, tostring(v))
      #|  end
      #|  print(table.concat(output, " "))
      #|end
      #|
      #|local ways = {
      #|  {highway="motorway", name="A", ref="M1", lanes="3"},
      #|  {highway="motorway_link", lanes="1"},
      #|  {highway="trunk"}, {highway="primary"}, {highway="secondary"}, {highway="tertiary"},
      #|  {highway="residential",name="Home",pronunciation="home"},
      #|  {highway="service",service="alley"}, {highway="service",service="parking_aisle"},
      #|  {highway="unclassified"}, {highway="living_street"}, {highway="track"},
      #|  {highway="path"}, {highway="footway"}, {highway="construction"},
      #|  {highway="primary",access="no"}, {highway="primary",access="private"},
      #|  {highway="primary",access="destination"}, {highway="primary",access="no",motor_vehicle="yes"},
      #|  {highway="primary",vehicle="no",motorcar="yes"},
      #|  {highway="primary",oneway="yes"}, {highway="primary",oneway="-1"},
      #|  {highway="motorway",oneway="no"}, {highway="primary",junction="roundabout"},
      #|  {highway="primary",junction="circular"}, {highway="primary",oneway="reversible"},
      #|  {route="ferry",duration="60"}, {route="ferry",duration="2:30"},
      #|  {route="ferry",duration="1:02:03"}, {route="ferry",duration="bad"},
      #|  {highway="primary",maxspeed="50"}, {highway="primary",maxspeed="25 mph"},
      #|  {highway="primary",maxspeed="none"}, {highway="primary",maxspeed="DE:urban"},
      #|  {highway="primary",["maxspeed:forward"]="30",["maxspeed:backward"]="40"},
      #|  {highway="primary",lanes="4",["lanes:forward"]="2",["lanes:backward"]="2"},
      #|  {highway="primary",lanes="2",["turn:lanes"]="left|through"},
      #|  {highway="primary",surface="gravel"}, {highway="primary",smoothness="bad"},
      #|  {highway="primary",toll="yes"}, {highway="primary",tunnel="yes"},
      #|  {highway="primary",maxheight="1"}, {highway="primary",maxwidth="1"},
      #|  {highway="primary",destination="Center",oneway="yes"},
      #|  {highway="primary",["access:forward"]="no",["access:backward"]="yes"},
      #|  {highway="primary",name="",ref="A;B",exits="1;2"},
      #|  {highway="primary",["maxspeed:advisory"]="15 mph"}, {highway="primary",bridge="movable"},
      #|}
      #|
      #|for i,tags in ipairs(ways) do
      #|  local result = new_result_way()
      #|  functions.process_way(profile, new_way(tags), result, new_relations())
      #|  print("way",i)
      #|  emit(result,"forward_speed backward_speed forward_rate backward_rate duration weight name ref forward_ref backward_ref pronunciation destinations exits turn_lanes_forward turn_lanes_backward forward_mode backward_mode highway_turn_classification access_turn_classification roundabout circular is_startpoint forward_restricted backward_restricted is_left_hand_driving")
      #|  emit(result.road_classification,"motorway_class link_class may_be_ignored road_priority_class num_lanes")
      #|  emit(result.forward_classes,"toll tunnel ferry restricted motorway")
      #|  emit(result.backward_classes,"toll tunnel ferry restricted motorway")
      #|end
      #|
      #|local nodes = {
      #|  {barrier="gate"}, {barrier="bollard"}, {barrier="bollard",bollard="rising"},
      #|  {barrier="height_restrictor",maxheight="1"}, {barrier="kerb",kerb="lowered"},
      #|  {highway="traffic_signals"}, {highway="traffic_signals",["traffic_signals:direction"]="forward"},
      #|  {highway="stop"}, {highway="stop",stop="minor"}, {highway="give_way"},
      #|  {highway="mini_roundabout"}, {access="no"}, {barrier="lift_gate"}, {highway="unknown"}
      #|}
      #|for i,tags in ipairs(nodes) do
      #|  tags._id = i
      #|  local result = new_result_node()
      #|  functions.process_node(profile,new_node(tags),result,new_relations())
      #|  print("node",i)
      #|  emit(result,"traffic_lights barrier")
      #|  for _,obs in ipairs(obstacle_map:get(i)) do emit(obs,"type direction duration weight") end
      #|end
      #|
      #|local turns = {
      #|  {angle=0.0,via=1}, {angle=30.0,via=2}, {angle=90.0,via=3},
      #|  {angle=-90.0,via=4}, {angle=180.0,is_u_turn=true,via=5},
      #|  {angle=0.0,number_of_roads=2,via=6}, {angle=-45.0,via=7},
      #|  {angle=15.0,number_of_roads=2,via=8,source_road={distance=5.0},target_road={distance=50.0}},
      #|  {angle=45.0,via=9,source_speed=10,roads_on_the_right={{speed=60}}},
      #|  {angle=45.0,via=9,source_speed=90}, {angle=60.0,via=10},
      #|  {angle=90.0,via=11,is_left_hand_driving=true},
      #|  {angle=120.0,via=12,target_restricted=true},
      #|  {angle=-120.0,via=13,source_is_roundabout=true},
      #|  {angle=0.0,via=14,number_of_roads=2,target_mode=mode.ferry}
      #|}
      #|for i,fields in ipairs(turns) do
      #|  local turn = new_turn(fields)
      #|  functions.process_turn(profile,turn)
      #|  print("turn",i)
      #|  emit(turn,"angle number_of_roads duration weight is_u_turn has_traffic_light is_left_hand_driving turn_type direction_modifier from via to")
      #|  emit(turn,"source_speed source_mode source_restricted source_is_motorway source_is_link source_is_roundabout source_number_of_lanes source_priority_class source_highway_turn_classification source_access_turn_classification")
      #|  emit(turn,"target_speed target_mode target_restricted target_is_motorway target_is_link target_is_roundabout target_number_of_lanes target_priority_class target_highway_turn_classification target_access_turn_classification")
      #|  local leg_fields = "speed distance priority_class is_restricted is_motorway is_link is_incoming is_outgoing number_of_lanes highway_turn_classification access_turn_classification"
      #|  emit(turn.source_road, leg_fields)
      #|  emit(turn.target_road, leg_fields)
      #|  for _,leg in ipairs(turn.roads_on_the_left) do emit(leg, leg_fields) end
      #|  for _,leg in ipairs(turn.roads_on_the_right) do emit(leg, leg_fields) end
      #|end
      #|local raster_functions = require("rasterbot")
      #|local raster_profile = raster_functions.setup()
      #|local segments = {
      #|  {weight=2.0, duration=3.0, distance=100.0,
      #|   source={lon=0.05, lat=0}, target={lon=0.15, lat=0.03},
      #|   flags={forward=false, backward=true}},
      #|  {weight=4.0, duration=6.0, distance=200.0,
      #|   source={lon=0.20, lat=0.08}, target={lon=0.10, lat=0.09},
      #|   flags={forward=true, backward=true}},
      #|  {weight=6.0, duration=9.0, distance=300.0,
      #|   source={lon=0.0, lat=0.01}, target={lon=0.30},
      #|   flags={backward=true}},
      #|}
      #|for i, sample in ipairs(segments) do
      #|  local segment = new_segment(sample)
      #|  raster_functions.process_segment(raster_profile, segment)
      #|  assert(segment.weight ~= sample.weight and segment.duration ~= sample.duration)
      #|  print("segment",i)
      #|  emit(segment,"weight duration distance")
      #|  emit(segment.source,"lon lat")
      #|  emit(segment.target,"lon lat")
      #|  emit(segment.flags,"forward backward")
      #|end
      #|
    ),
    (
      #|way	1
      #|forward_speed=90.0 backward_speed=90.0 forward_rate=25.0 backward_rate=25.0 duration=-1.0 weight=-1.0 name=A ref=M1 forward_ref=M1 backward_ref=M1 pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=true link_class=false may_be_ignored=false road_priority_class=0 num_lanes=3
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=true
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=true
      #|way	2
      #|forward_speed=45.0 backward_speed=45.0 forward_rate=6.25 backward_rate=6.25 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=true link_class=true may_be_ignored=false road_priority_class=1 num_lanes=1
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=true
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=true
      #|way	3
      #|forward_speed=85.0 backward_speed=85.0 forward_rate=23.6111 backward_rate=23.6111 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=true link_class=false may_be_ignored=false road_priority_class=2 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	4
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	5
      #|forward_speed=55.0 backward_speed=55.0 forward_rate=15.2778 backward_rate=15.2778 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=6 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	6
      #|forward_speed=40.0 backward_speed=40.0 forward_rate=11.1111 backward_rate=11.1111 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=8 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	7
      #|forward_speed=25.0 backward_speed=25.0 forward_rate=6.94444 backward_rate=6.94444 duration=-1.0 weight=-1.0 name=Home ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=10 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	8
      #|forward_speed=15.0 backward_speed=15.0 forward_rate=2.08333 backward_rate=2.08333 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=true road_priority_class=12 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	9
      #|forward_speed=15.0 backward_speed=15.0 forward_rate=2.08333 backward_rate=2.08333 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=true road_priority_class=12 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	10
      #|forward_speed=25.0 backward_speed=25.0 forward_rate=6.94444 backward_rate=6.94444 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=15 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	11
      #|forward_speed=10.0 backward_speed=10.0 forward_rate=2.77778 backward_rate=2.77778 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=11 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	12
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	13
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	14
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	15
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	16
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=0 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	17
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=true backward_restricted=true is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=true motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=true motorway=nil
      #|way	18
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=true backward_restricted=true is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=true motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=true motorway=nil
      #|way	19
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	20
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	21
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	22
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=0 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	23
      #|forward_speed=90.0 backward_speed=90.0 forward_rate=25.0 backward_rate=25.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=true link_class=false may_be_ignored=false road_priority_class=0 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=true
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=true
      #|way	24
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=true circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	25
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=true is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	26
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	27
      #|forward_speed=5.0 backward_speed=5.0 forward_rate=1.38889 backward_rate=1.38889 duration=60.0 weight=60.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=4 backward_mode=4 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=false forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=true road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|way	28
      #|forward_speed=5.0 backward_speed=5.0 forward_rate=1.38889 backward_rate=1.38889 duration=150.0 weight=150.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=4 backward_mode=4 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=false forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=true road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|way	29
      #|forward_speed=5.0 backward_speed=5.0 forward_rate=1.38889 backward_rate=1.38889 duration=3723.0 weight=3723.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=4 backward_mode=4 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=false forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=true road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|way	30
      #|forward_speed=5.0 backward_speed=5.0 forward_rate=1.38889 backward_rate=1.38889 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=4 backward_mode=4 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=false forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=true road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=true restricted=nil motorway=nil
      #|way	31
      #|forward_speed=40.0 backward_speed=40.0 forward_rate=11.1111 backward_rate=11.1111 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	32
      #|forward_speed=32.18 backward_speed=32.18 forward_rate=8.93889 backward_rate=8.93889 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	33
      #|forward_speed=112.0 backward_speed=112.0 forward_rate=31.1111 backward_rate=31.1111 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	34
      #|forward_speed=40.0 backward_speed=40.0 forward_rate=11.1111 backward_rate=11.1111 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	35
      #|forward_speed=24.0 backward_speed=32.0 forward_rate=6.66667 backward_rate=8.88889 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	36
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=4
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	37
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward=left|through turn_lanes_backward=left|through forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=2
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	38
      #|forward_speed=40.0 backward_speed=40.0 forward_rate=11.1111 backward_rate=11.1111 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	39
      #|forward_speed=40.0 backward_speed=40.0 forward_rate=11.1111 backward_rate=11.1111 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	40
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=true tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=true tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	41
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=true ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=true ferry=nil restricted=nil motorway=nil
      #|way	42
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=0 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	43
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=0 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=31 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	44
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations=Center exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	45
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=0 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	46
      #|forward_speed=65.0 backward_speed=65.0 forward_rate=18.0556 backward_rate=18.0556 duration=-1.0 weight=-1.0 name= ref=A;B forward_ref=A;B backward_ref=A;B pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	47
      #|forward_speed=19.308 backward_speed=19.308 forward_rate=5.36333 backward_rate=5.36333 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|way	48
      #|forward_speed=5.0 backward_speed=5.0 forward_rate=1.38889 backward_rate=1.38889 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|motorway_class=false link_class=false may_be_ignored=false road_priority_class=4 num_lanes=0
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|toll=nil tunnel=nil ferry=nil restricted=nil motorway=nil
      #|node	1
      #|traffic_lights=0 barrier=false
      #|type=1024 direction=3 duration=60.0 weight=0.0
      #|node	2
      #|traffic_lights=0 barrier=false
      #|type=1 direction=0 duration=0.0 weight=0.0
      #|node	3
      #|traffic_lights=0 barrier=false
      #|node	4
      #|traffic_lights=0 barrier=false
      #|type=1 direction=0 duration=0.0 weight=0.0
      #|node	5
      #|traffic_lights=0 barrier=false
      #|node	6
      #|traffic_lights=0 barrier=false
      #|type=2 direction=0 duration=2.0 weight=0.0
      #|node	7
      #|traffic_lights=0 barrier=false
      #|type=2 direction=1 duration=2.0 weight=0.0
      #|node	8
      #|traffic_lights=0 barrier=false
      #|type=4 direction=0 duration=2.0 weight=0.0
      #|node	9
      #|traffic_lights=0 barrier=false
      #|type=512 direction=0 duration=2.0 weight=0.0
      #|node	10
      #|traffic_lights=0 barrier=false
      #|type=8 direction=0 duration=1.0 weight=0.0
      #|node	11
      #|traffic_lights=0 barrier=false
      #|type=64 direction=0 duration=0.0 weight=0.0
      #|node	12
      #|traffic_lights=0 barrier=false
      #|type=1 direction=0 duration=0.0 weight=0.0
      #|node	13
      #|traffic_lights=0 barrier=false
      #|type=1024 direction=3 duration=60.0 weight=0.0
      #|node	14
      #|traffic_lights=0 barrier=false
      #|turn	1
      #|angle=0.0 number_of_roads=3 duration=60.0069 weight=60.0069 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=1 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	2
      #|angle=30.0 number_of_roads=3 duration=0.0516121 weight=0.0516121 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=2 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	3
      #|angle=90.0 number_of_roads=3 duration=2.10526 weight=2.10526 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=3 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	4
      #|angle=-90.0 number_of_roads=3 duration=7.32009 weight=7.32009 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=4 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	5
      #|angle=180.0 number_of_roads=3 duration=27.4548 weight=27.4548 is_u_turn=true has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=5 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	6
      #|angle=0.0 number_of_roads=2 duration=2.0 weight=2.0 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=6 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	7
      #|angle=-45.0 number_of_roads=3 duration=3.54181 weight=3.54181 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=7 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	8
      #|angle=15.0 number_of_roads=2 duration=0.0 weight=0.0 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=8 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=5.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=50.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	9
      #|angle=45.0 number_of_roads=3 duration=2.13972 weight=2.13972 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=9 to=1
      #|source_speed=10 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=60 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	10
      #|angle=45.0 number_of_roads=3 duration=0.139716 weight=0.139716 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=9 to=1
      #|source_speed=90 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	11
      #|angle=60.0 number_of_roads=3 duration=1.37073 weight=1.37073 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=10 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	12
      #|angle=90.0 number_of_roads=3 duration=7.32009 weight=7.32009 is_u_turn=false has_traffic_light=false is_left_hand_driving=true turn_type=0 direction_modifier=0 from=1 via=11 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	13
      #|angle=120.0 number_of_roads=3 duration=5.59091 weight=32767.0 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=12 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=true target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	14
      #|angle=-120.0 number_of_roads=3 duration=67.2254 weight=67.2254 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=13 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=true source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=1 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|turn	15
      #|angle=0.0 number_of_roads=2 duration=0.00691875 weight=0.00691875 is_u_turn=false has_traffic_light=false is_left_hand_driving=false turn_type=0 direction_modifier=0 from=1 via=14 to=1
      #|source_speed=36 source_mode=1 source_restricted=false source_is_motorway=false source_is_link=false source_is_roundabout=false source_number_of_lanes=0 source_priority_class=0 source_highway_turn_classification=0 source_access_turn_classification=0
      #|target_speed=36 target_mode=4 target_restricted=false target_is_motorway=false target_is_link=false target_is_roundabout=false target_number_of_lanes=0 target_priority_class=0 target_highway_turn_classification=0 target_access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|speed=36 distance=30.0 priority_class=0 is_restricted=false is_motorway=false is_link=false is_incoming=false is_outgoing=true number_of_lanes=0 highway_turn_classification=0 access_turn_classification=0
      #|evaluating segment: 5 15
      #|   slope: 0.1
      #|   was weight: 2.0
      #|   new weight: 4.0
      #|   was duration: 3.0
      #|   new duration: 6.0
      #|segment	1
      #|weight=4.0 duration=6.0 distance=100.0
      #|lon=0.05 lat=0.0
      #|lon=0.15 lat=0.03
      #|forward=false backward=true
      #|evaluating segment: 20 10
      #|   slope: -0.05
      #|   was weight: 4.0
      #|   new weight: 3.2
      #|   was duration: 6.0
      #|   new duration: 4.8
      #|segment	2
      #|weight=3.2 duration=4.8 distance=200.0
      #|lon=0.2 lat=0.08
      #|lon=0.1 lat=0.09
      #|forward=true backward=true
      #|evaluating segment: 0 30
      #|   slope: 0.1
      #|   was weight: 6.0
      #|   new weight: 12.0
      #|   was duration: 9.0
      #|   new duration: 18.0
      #|segment	3
      #|weight=12.0 duration=18.0 distance=300.0
      #|lon=0.0 lat=0.01
      #|lon=0.3 lat=0.1
      #|forward=true backward=true
      #|
    ),
  ),
  (
    "profile/driver_testbot.lua",
    (
      #|package.path = assert(os.getenv("LUATEST_PROFILES")) .. "/?.lua;" .. package.path
      #|local functions = require("testbot")
      #|local profile = functions.setup()
      #|local ways = {
      #|  {highway="primary"}, {highway="secondary"}, {highway="tertiary"}, {highway="steps"},
      #|  {highway="river"}, {highway="motorway"}, {highway="residential"}, {highway="primary",name="Main"},
      #|  {route="ferry",duration="5"}, {route="ferry",duration="1:02:03"},
      #|  {highway="primary",maxspeed="20"}, {highway="primary",maxspeed="0"},
      #|  {highway="primary",["maxspeed:forward"]="15",["maxspeed:backward"]="23"},
      #|  {highway="primary",oneway="-1"}, {highway="primary",oneway="yes"},
      #|  {highway="primary",oneway="false",junction="roundabout"},
      #|  {highway="primary",junction="roundabout"}, {highway="primary",toll="yes"},
      #|}
      #|for i,tags in ipairs(ways) do
      #|  local result = new_result_way()
      #|  functions.process_way(profile,new_way(tags),result)
      #|  print("way", i)
      #|  local output = {}
      #|  for k in ("forward_speed backward_speed forward_rate backward_rate duration weight name ref forward_ref backward_ref pronunciation destinations exits turn_lanes_forward turn_lanes_backward forward_mode backward_mode highway_turn_classification access_turn_classification roundabout circular is_startpoint forward_restricted backward_restricted is_left_hand_driving"):gmatch("%S+") do
      #|    output[#output+1] = string.format("%s=%s",k,tostring(result[k]))
      #|  end
      #|  print(table.concat(output," "))
      #|  local road = result.road_classification
      #|  print("road",road.motorway_class,road.link_class,road.may_be_ignored,road.road_priority_class,road.num_lanes)
      #|  for _,classes in ipairs{result.forward_classes,result.backward_classes} do
      #|    print("classes",classes.motorway,classes.toll,classes.tunnel,classes.ferry,classes.restricted)
      #|  end
      #|end
      #|
    ),
    (
      #|way	1
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	2
      #|forward_speed=18.0 backward_speed=18.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	3
      #|forward_speed=12.0 backward_speed=12.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	4
      #|forward_speed=6.0 backward_speed=6.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=9 backward_mode=8 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	5
      #|forward_speed=36.0 backward_speed=16.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=11 backward_mode=10 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	6
      #|forward_speed=24.0 backward_speed=24.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	true	nil	nil	nil	nil
      #|classes	true	nil	nil	nil	nil
      #|way	7
      #|forward_speed=24.0 backward_speed=24.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	8
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name=Main ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	9
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=5.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=12 backward_mode=12 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	10
      #|forward_speed=-1.0 backward_speed=-1.0 forward_rate=-1.0 backward_rate=-1.0 duration=3723.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=12 backward_mode=12 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	11
      #|forward_speed=20.0 backward_speed=20.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	12
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	13
      #|forward_speed=15.0 backward_speed=23.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	14
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=0 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	15
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	16
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=true circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	17
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=0 highway_turn_classification=0 access_turn_classification=0 roundabout=true circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	nil	nil	nil	nil
      #|classes	nil	nil	nil	nil	nil
      #|way	18
      #|forward_speed=36.0 backward_speed=36.0 forward_rate=-1.0 backward_rate=-1.0 duration=-1.0 weight=-1.0 name= ref= forward_ref= backward_ref= pronunciation= destinations= exits= turn_lanes_forward= turn_lanes_backward= forward_mode=1 backward_mode=1 highway_turn_classification=0 access_turn_classification=0 roundabout=false circular=false is_startpoint=true forward_restricted=false backward_restricted=false is_left_hand_driving=false
      #|road	false	false	false	31	0
      #|classes	nil	true	nil	nil	nil
      #|classes	nil	true	nil	nil	nil
      #|
    ),
  ),
]

///|
let profile_files : Array[(String, String)] = [
  (
    "profiles/bicycle.lua",
    (
      #|-- Bicycle profile
      #|
      #|api_version = 4
      #|
      #|Set = require('lib/set')
      #|Sequence = require('lib/sequence')
      #|Handlers = require("lib/way_handlers")
      #|TrafficSignal = require("lib/traffic_signal")
      #|find_access_tag = require("lib/access").find_access_tag
      #|resolve_access = require("lib/access").resolve_access
      #|Tags = require('lib/tags')
      #|limit = require("lib/maxspeed").limit
      #|Measure = require("lib/measure")
      #|
      #|function setup()
      #|  local default_speed = 15
      #|  local walking_speed = 4
      #|
      #|  return {
      #|    properties = {
      #|      u_turn_penalty                = 20,
      #|      traffic_signal_penalty        = 2,
      #|      --weight_name                   = 'cyclability',
      #|      weight_name                   = 'duration',
      #|      process_call_tagless_node     = false,
      #|      max_speed_for_map_matching    = 40/3.6, -- kmph -> m/s (reduced from 110 to realistic bicycle speed)
      #|      use_turn_restrictions         = true,
      #|      continue_straight_at_waypoint = false,
      #|      mode_change_penalty           = 30,
      #|    },
      #|
      #|    default_mode              = mode.cycling,
      #|    default_speed             = default_speed,
      #|    walking_speed             = walking_speed,
      #|    oneway_handling           = true,
      #|    turn_penalty              = 6,
      #|    turn_bias                 = 1.4,
      #|    use_public_transport      = true,
      #|
      #|    -- Exclude narrow ways, in particular to route with cargo bike
      #|    width                     = nil, -- Cargo bike could 0.5 width, in meters
      #|    exclude_cargo_bike        = false,
      #|
      #|    -- Maximum speed for recreational cycling
      #|    vehicle_max_speed         = 21, -- in km/h, realistic for recreational bikers
      #|
      #|    allowed_start_modes = Set {
      #|      mode.cycling,
      #|      mode.pushing_bike
      #|    },
      #|
      #|    barrier_blacklist = Set {
      #|      'yes',
      #|      'wall',
      #|      'fence'
      #|    },
      #|
      #|    access_tag_whitelist = Set {
      #|      'yes',
      #|      'permissive',
      #|      'designated'
      #|    },
      #|
      #|    access_tag_blacklist = Set {
      #|      'no',
      #|      'private',
      #|      'agricultural',
      #|      'forestry',
      #|      'delivery',
      #|      -- When a way is tagged with `use_sidepath` a parallel way suitable for
      #|      -- cyclists is mapped and must be used instead (by law). This tag is
      #|      -- used on ways that normally may be used by cyclists, but not when
      #|      -- a signposted parallel cycleway is available. For purposes of routing
      #|      -- cyclists, this value should be treated as 'no access for bicycles'.
      #|      'use_sidepath'
      #|    },
      #|
      #|    restricted_access_tag_list = Set { },
      #|
      #|    restricted_highway_whitelist = Set { },
      #|
      #|    -- tags disallow access to in combination with highway=service
      #|    service_access_tag_blacklist = Set { },
      #|
      #|    construction_whitelist = Set {
      #|      'no',
      #|      'widening',
      #|      'minor',
      #|    },
      #|
      #|    access_tags_hierarchy = Sequence {
      #|      'bicycle',
      #|      'vehicle',
      #|      'access'
      #|    },
      #|
      #|    restrictions = Set {
      #|      'bicycle'
      #|    },
      #|
      #|    cycleway_tags = Set {
      #|      'track',
      #|      'lane',
      #|      'share_busway',
      #|      'sharrow',
      #|      'shared',
      #|      'shared_lane'
      #|    },
      #|
      #|    opposite_cycleway_tags = Set {
      #|      'opposite',
      #|      'opposite_lane',
      #|      'opposite_track',
      #|    },
      #|
      #|    -- reduce the driving speed by 30% for unsafe roads
      #|    -- only used for cyclability metric
      #|    unsafe_highway_list = {
      #|      primary = 0.5,
      #|      secondary = 0.65,
      #|      tertiary = 0.8,
      #|      primary_link = 0.5,
      #|      secondary_link = 0.65,
      #|      tertiary_link = 0.8,
      #|    },
      #|
      #|    service_penalties = {
      #|      alley             = 0.5,
      #|    },
      #|
      #|    bicycle_speeds = {
      #|      cycleway = default_speed,
      #|      primary = default_speed,
      #|      primary_link = default_speed,
      #|      secondary = default_speed,
      #|      secondary_link = default_speed,
      #|      tertiary = default_speed,
      #|      tertiary_link = default_speed,
      #|      residential = default_speed,
      #|      unclassified = default_speed,
      #|      living_street = default_speed,
      #|      service = default_speed,
      #|      track = 12,
      #|      path = 13
      #|    },
      #|
      #|    pedestrian_speeds = {
      #|      footway = walking_speed,
      #|      pedestrian = walking_speed,
      #|      steps = 2
      #|    },
      #|
      #|    railway_speeds = {
      #|      train = 10,
      #|      railway = 10,
      #|      subway = 10,
      #|      light_rail = 10,
      #|      monorail = 10,
      #|      tram = 10
      #|    },
      #|
      #|    platform_speeds = {
      #|      platform = walking_speed
      #|    },
      #|
      #|    amenity_speeds = {
      #|      parking = 10,
      #|      parking_entrance = 10
      #|    },
      #|
      #|    man_made_speeds = {
      #|      pier = walking_speed
      #|    },
      #|
      #|    route_speeds = {
      #|      ferry = 5
      #|    },
      #|
      #|    bridge_speeds = {
      #|      movable = 5
      #|    },
      #|
      #|    surface_speeds = {
      #|      asphalt = default_speed,
      #|      chipseal = default_speed,
      #|      concrete = default_speed,
      #|      concrete_lanes = default_speed,
      #|      wood = 10,
      #|      metal = 10,
      #|      ["cobblestone:flattened"] = 10,
      #|      paving_stones = 10,
      #|      compacted = 10,
      #|      cobblestone = 7,
      #|      unpaved = 6,
      #|      fine_gravel = 10,
      #|      gravel = 6,
      #|      pebblestone = 6,
      #|      grass_paver = 6,
      #|      ground = 10,
      #|      dirt = 8,
      #|      earth = 6,
      #|      laterite = 5,
      #|      grass = 6,
      #|      mud = 3,
      #|      sand = 3,
      #|      woodchips = 3,
      #|      sett = 9
      #|    },
      #|
      #|    classes = Sequence {
      #|        'ferry', 'tunnel'
      #|    },
      #|
      #|    -- Which classes should be excludable
      #|    -- This increases memory usage so its disabled by default.
      #|    excludable = Sequence {
      #|--        Set {'ferry'}
      #|    },
      #|
      #|    tracktype_speeds = {
      #|    },
      #|
      #|    smoothness_speeds = {
      #|    },
      #|
      #|    avoid = Set {
      #|      'impassable',
      #|      'construction',
      #|      'proposed',
      #|      'motorroad'
      #|    }
      #|  }
      #|end
      #|
      #|function process_node(profile, node, result)
      #|  -- parse access and barrier tags
      #|  local highway = node:get_value_by_key("highway")
      #|  local is_crossing = highway and highway == "crossing"
      #|
      #|  local access = find_access_tag(node, profile.access_tags_hierarchy)
      #|  if access and access ~= "" then
      #|    -- access restrictions on crossing nodes are not relevant for
      #|    -- the traffic on the road
      #|    if profile.access_tag_blacklist[access] and not is_crossing then
      #|      result.barrier = true
      #|    end
      #|  else
      #|    local barrier = node:get_value_by_key("barrier")
      #|    if barrier and "" ~= barrier then
      #|      -- make an exception for fence with sensory=audible/audio (virtual livestock fences)
      #|      local sensory = node:get_value_by_key("sensory")
      #|      local audible_fence = barrier == "fence" and sensory and (sensory == "audible" or sensory == "audio")
      #|
      #|      if profile.barrier_blacklist[barrier] and not audible_fence then
      #|        result.barrier = true
      #|      end
      #|    end
      #|  end
      #|
      #|  if profile.exclude_cargo_bike then
      #|    local cargo_bike = node:get_value_by_key("cargo_bike")
      #|    if cargo_bike and cargo_bike == "no" then
      #|      result.barrier = true
      #|    end
      #|  end
      #|
      #|  -- width
      #|  if profile.width then
      #|    -- From barrier=cycle_barrier or other barriers
      #|    local maxwidth_physical = node:get_value_by_key("maxwidth:physical")
      #|    local maxwidth_physical_meter = maxwidth_physical and Measure.parse_value_meters(maxwidth_physical) or 99
      #|    local opening = node:get_value_by_key("opening")
      #|    local opening_meter = opening and Measure.parse_value_meters(opening) or 99
      #|    local width_meter = math.min(maxwidth_physical_meter, opening_meter)
      #|
      #|    if width_meter and width_meter < profile.width then
      #|      result.barrier = true
      #|    end
      #|  end
      #|
      #|  -- check if node is a traffic light
      #|  result.traffic_lights = TrafficSignal.get_value(node)
      #|end
      #|
      #|function handle_bicycle_tags(profile,way,result,data)
      #|    -- initial routability check, filters out buildings, boundaries, etc
      #|  data.route = way:get_value_by_key("route")
      #|  data.man_made = way:get_value_by_key("man_made")
      #|  data.railway = way:get_value_by_key("railway")
      #|  data.amenity = way:get_value_by_key("amenity")
      #|  data.public_transport = way:get_value_by_key("public_transport")
      #|  data.bridge = way:get_value_by_key("bridge")
      #|
      #|  if (not data.highway or data.highway == '') and
      #|  (not data.route or data.route == '') and
      #|  (not profile.use_public_transport or not data.railway or data.railway=='') and
      #|  (not data.amenity or data.amenity=='') and
      #|  (not data.man_made or data.man_made=='') and
      #|  (not data.public_transport or data.public_transport=='') and
      #|  (not data.bridge or data.bridge=='')
      #|  then
      #|    return false
      #|  end
      #|
      #|  -- access (supports directional tags like vehicle:forward=agricultural)
      #|  data.access = find_access_tag(way, profile.access_tags_hierarchy)
      #|  data.forward_access, data.backward_access =
      #|      Tags.get_forward_backward_by_set(way, data, profile.access_tags_hierarchy)
      #|  data.forward_access = resolve_access(data.forward_access, profile)
      #|  data.backward_access = resolve_access(data.backward_access, profile)
      #|  if (data.access and profile.access_tag_blacklist[data.access])
      #|      or (data.forward_access and data.backward_access
      #|          and profile.access_tag_blacklist[data.forward_access]
      #|          and profile.access_tag_blacklist[data.backward_access]) then
      #|    return false
      #|  end
      #|
      #|  -- other tags
      #|  data.junction = way:get_value_by_key("junction")
      #|  data.maxspeed = Measure.get_max_speed(way:get_value_by_key ("maxspeed")) or 0
      #|  data.maxspeed_forward = Measure.get_max_speed(way:get_value_by_key("maxspeed:forward")) or 0
      #|  data.maxspeed_backward = Measure.get_max_speed(way:get_value_by_key("maxspeed:backward")) or 0
      #|  data.barrier = way:get_value_by_key("barrier")
      #|  data.oneway = way:get_value_by_key("oneway")
      #|  data.oneway_bicycle = way:get_value_by_key("oneway:bicycle")
      #|  local cycleway = way:get_value_by_key("cycleway")
      #|  data.cycleway = cycleway and cycleway or way:get_value_by_key("cycleway:both")
      #|  data.cycleway_left = way:get_value_by_key("cycleway:left")
      #|  data.cycleway_right = way:get_value_by_key("cycleway:right")
      #|  data.duration = way:get_value_by_key("duration")
      #|  data.service = way:get_value_by_key("service")
      #|  data.foot = way:get_value_by_key("foot")
      #|  data.foot_forward = way:get_value_by_key("foot:forward")
      #|  data.foot_backward = way:get_value_by_key("foot:backward")
      #|  data.bicycle = way:get_value_by_key("bicycle")
      #|
      #|  speed_handler(profile,way,result,data)
      #|
      #|  oneway_handler(profile,way,result,data)
      #|
      #|  cycleway_handler(profile,way,result,data)
      #|
      #|  bike_push_handler(profile,way,result,data)
      #|
      #|  -- width should be after bike_push
      #|  width_handler(profile,way,result,data)
      #|
      #|  -- Apply maxspeed to respect legal speed limits when lower than bicycle speed
      #|  -- This ensures bicycles adhere to speed restrictions (e.g., maxspeed=10 in residential areas)
      #|  limit( result, data.maxspeed, data.maxspeed_forward, data.maxspeed_backward )
      #|
      #|  -- not routable if no speed assigned
      #|  -- this avoid assertions in debug builds
      #|  if result.forward_speed <= 0 and result.duration <= 0 then
      #|    result.forward_mode = mode.inaccessible
      #|  end
      #|  if result.backward_speed <= 0 and result.duration <= 0 then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|
      #|  safety_handler(profile,way,result,data)
      #|
      #|  -- Apply per-direction access blacklisting for directional tags
      #|  -- (e.g. vehicle:forward=agricultural blocks only the forward direction)
      #|  if data.forward_access and profile.access_tag_blacklist[data.forward_access] then
      #|    result.forward_mode = mode.inaccessible
      #|    result.forward_speed = 0
      #|  end
      #|  if data.backward_access and profile.access_tag_blacklist[data.backward_access] then
      #|    result.backward_mode = mode.inaccessible
      #|    result.backward_speed = 0
      #|  end
      #|end
      #|
      #|-- Block ways where the cycleway is mapped as a separate parallel way.
      #|-- Tags like `cycleway=separate`, `cycleway:both=separate`, or
      #|-- `cycleway:left/right=separate` indicate that the bicycle path is
      #|-- already captured by a distinct OSM way, so routing along this
      #|-- carriageway would duplicate it. Explicit bicycle access tags
      #|-- (e.g. bicycle=yes/permissive/designated/destination) can still override this inference.
      #|local function handle_cycleway_separate(profile, way, result, data)
      #|  local cycleway = data.cycleway or way:get_value_by_key('cycleway')
      #|  local cycleway_both = way:get_value_by_key('cycleway:both')
      #|  local cycleway_left = data.cycleway_left or way:get_value_by_key('cycleway:left')
      #|  local cycleway_right = data.cycleway_right or way:get_value_by_key('cycleway:right')
      #|
      #|  if cycleway ~= 'separate' and cycleway_both ~= 'separate'
      #|      and cycleway_left ~= 'separate' and cycleway_right ~= 'separate' then
      #|    return
      #|  end
      #|
      #|  -- Only an explicit bicycle=yes/permissive/designated/destination tag overrides
      #|  -- the cycleway inference; values resolved through the vehicle or access hierarchy
      #|  -- (e.g. vehicle=yes) are intentionally not sufficient.
      #|  local bicycle_tag = way:get_value_by_key('bicycle')
      #|  local bicycle_override = Set { 'yes', 'permissive', 'designated', 'destination' }
      #|  if bicycle_tag and bicycle_override[bicycle_tag] then
      #|    return
      #|  end
      #|
      #|  result.forward_mode = mode.inaccessible
      #|  result.backward_mode = mode.inaccessible
      #|  return false
      #|end
      #|
      #|function speed_handler(profile,way,result,data)
      #|
      #|  data.way_type_allows_pushing = false
      #|
      #|  -- speed
      #|  local bridge_speed = profile.bridge_speeds[data.bridge]
      #|  if (bridge_speed and bridge_speed > 0) then
      #|    data.highway = data.bridge
      #|    if data.duration and durationIsValid(data.duration) then
      #|      result.duration = math.max( parseDuration(data.duration), 1 )
      #|    end
      #|    result.forward_speed = bridge_speed
      #|    result.backward_speed = bridge_speed
      #|    data.way_type_allows_pushing = true
      #|  elseif profile.route_speeds[data.route] then
      #|    -- ferries (doesn't cover routes tagged using relations)
      #|    result.forward_mode = mode.ferry
      #|    result.backward_mode = mode.ferry
      #|    if data.duration and durationIsValid(data.duration) then
      #|      result.duration = math.max( 1, parseDuration(data.duration) )
      #|    else
      #|       result.forward_speed = profile.route_speeds[data.route]
      #|       result.backward_speed = profile.route_speeds[data.route]
      #|    end
      #|  -- railway platforms (old tagging scheme)
      #|  elseif data.railway and profile.platform_speeds[data.railway] then
      #|    result.forward_speed = profile.platform_speeds[data.railway]
      #|    result.backward_speed = profile.platform_speeds[data.railway]
      #|    data.way_type_allows_pushing = true
      #|  -- public_transport platforms (new tagging platform)
      #|  elseif data.public_transport and profile.platform_speeds[data.public_transport] then
      #|    result.forward_speed = profile.platform_speeds[data.public_transport]
      #|    result.backward_speed = profile.platform_speeds[data.public_transport]
      #|    data.way_type_allows_pushing = true
      #|  -- railways
      #|  elseif profile.use_public_transport and data.railway and profile.railway_speeds[data.railway] and profile.access_tag_whitelist[data.access] then
      #|    result.forward_mode = mode.train
      #|    result.backward_mode = mode.train
      #|    result.forward_speed = profile.railway_speeds[data.railway]
      #|    result.backward_speed = profile.railway_speeds[data.railway]
      #|  elseif data.amenity and profile.amenity_speeds[data.amenity] then
      #|    -- parking areas
      #|    result.forward_speed = profile.amenity_speeds[data.amenity]
      #|    result.backward_speed = profile.amenity_speeds[data.amenity]
      #|    data.way_type_allows_pushing = true
      #|  elseif profile.bicycle_speeds[data.highway] then
      #|    -- regular ways
      #|    result.forward_speed = profile.bicycle_speeds[data.highway]
      #|    result.backward_speed = profile.bicycle_speeds[data.highway]
      #|    data.way_type_allows_pushing = true
      #|  elseif data.access and profile.access_tag_whitelist[data.access]  then
      #|    -- unknown way, but valid access tag
      #|    result.forward_speed = profile.default_speed
      #|    result.backward_speed = profile.default_speed
      #|    data.way_type_allows_pushing = true
      #|  end
      #|end
      #|
      #|function oneway_handler(profile,way,result,data)
      #|  -- oneway
      #|  data.implied_oneway = data.junction == "roundabout" or data.junction == "circular" or data.highway == "motorway"
      #|  data.reverse = false
      #|
      #|  if data.oneway_bicycle == "yes" or data.oneway_bicycle == "1" or data.oneway_bicycle == "true" then
      #|    result.backward_mode = mode.inaccessible
      #|  elseif data.oneway_bicycle == "no" or data.oneway_bicycle == "0" or data.oneway_bicycle == "false" then
      #|   -- prevent other cases
      #|  elseif data.oneway_bicycle == "-1" then
      #|    result.forward_mode = mode.inaccessible
      #|    data.reverse = true
      #|  elseif data.oneway == "yes" or data.oneway == "1" or data.oneway == "true" then
      #|    result.backward_mode = mode.inaccessible
      #|  elseif data.oneway == "no" or data.oneway == "0" or data.oneway == "false" then
      #|    -- prevent other cases
      #|  elseif data.oneway == "-1" then
      #|    result.forward_mode = mode.inaccessible
      #|    data.reverse = true
      #|  elseif data.implied_oneway then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|end
      #|
      #|function cycleway_handler(profile,way,result,data)
      #|  -- cycleway
      #|  data.has_cycleway_forward = false
      #|  data.has_cycleway_backward = false
      #|  data.is_twoway = result.forward_mode ~= mode.inaccessible and result.backward_mode ~= mode.inaccessible and not data.implied_oneway
      #|
      #|  -- cycleways on normal roads
      #|  if data.is_twoway then
      #|    if data.cycleway and profile.cycleway_tags[data.cycleway] then
      #|      data.has_cycleway_backward = true
      #|      data.has_cycleway_forward = true
      #|    end
      #|    if (data.cycleway_right and profile.cycleway_tags[data.cycleway_right]) or (data.cycleway_left and profile.opposite_cycleway_tags[data.cycleway_left]) then
      #|      data.has_cycleway_forward = true
      #|    end
      #|    if (data.cycleway_left and profile.cycleway_tags[data.cycleway_left]) or (data.cycleway_right and profile.opposite_cycleway_tags[data.cycleway_right]) then
      #|      data.has_cycleway_backward = true
      #|    end
      #|  else
      #|    local has_twoway_cycleway = (data.cycleway and profile.opposite_cycleway_tags[data.cycleway]) or (data.cycleway_right and profile.opposite_cycleway_tags[data.cycleway_right]) or (data.cycleway_left and profile.opposite_cycleway_tags[data.cycleway_left])
      #|    local has_opposite_cycleway = (data.cycleway_left and profile.opposite_cycleway_tags[data.cycleway_left]) or (data.cycleway_right and profile.opposite_cycleway_tags[data.cycleway_right])
      #|    local has_oneway_cycleway = (data.cycleway and profile.cycleway_tags[data.cycleway]) or (data.cycleway_right and profile.cycleway_tags[data.cycleway_right]) or (data.cycleway_left and profile.cycleway_tags[data.cycleway_left])
      #|
      #|    -- set cycleway even though it is an one-way if opposite is tagged
      #|    if has_twoway_cycleway then
      #|      data.has_cycleway_backward = true
      #|      data.has_cycleway_forward = true
      #|    elseif has_opposite_cycleway then
      #|      if not data.reverse then
      #|        data.has_cycleway_backward = true
      #|      else
      #|        data.has_cycleway_forward = true
      #|      end
      #|    elseif has_oneway_cycleway then
      #|      if not data.reverse then
      #|        data.has_cycleway_forward = true
      #|      else
      #|        data.has_cycleway_backward = true
      #|      end
      #|
      #|    end
      #|  end
      #|
      #|  if data.has_cycleway_backward then
      #|    result.backward_mode = mode.cycling
      #|    result.backward_speed = profile.bicycle_speeds["cycleway"]
      #|  end
      #|
      #|  if data.has_cycleway_forward then
      #|    result.forward_mode = mode.cycling
      #|    result.forward_speed = profile.bicycle_speeds["cycleway"]
      #|  end
      #|end
      #|
      #|function width_handler(profile,way,result,data)
      #|  if profile.exclude_cargo_bike then
      #|    local cargo_bike = way:get_value_by_key("cargo_bike")
      #|    if cargo_bike and cargo_bike == "no" then
      #|      result.forward_mode = mode.inaccessible
      #|      result.backward_mode = mode.inaccessible
      #|    end
      #|  end
      #|
      #|  if profile.width then
      #|    local width = way:get_value_by_key("width")
      #|    if width then
      #|      local width_meter = Measure.parse_value_meters(width)
      #|      if width_meter and width_meter < profile.width then
      #|        result.forward_mode = mode.inaccessible
      #|        result.backward_mode = mode.inaccessible
      #|      end
      #|    end
      #|  end
      #|end
      #|
      #|function bike_push_handler(profile,way,result,data)
      #|  -- pushing bikes - if no other mode found
      #|  if result.forward_mode == mode.inaccessible or result.backward_mode == mode.inaccessible or
      #|    result.forward_speed == -1 or result.backward_speed == -1 then
      #|    if data.foot ~= 'no' then
      #|      local push_forward_speed = nil
      #|      local push_backward_speed = nil
      #|
      #|      if profile.pedestrian_speeds[data.highway] then
      #|        push_forward_speed = profile.pedestrian_speeds[data.highway]
      #|        push_backward_speed = profile.pedestrian_speeds[data.highway]
      #|      elseif data.man_made and profile.man_made_speeds[data.man_made] then
      #|        push_forward_speed = profile.man_made_speeds[data.man_made]
      #|        push_backward_speed = profile.man_made_speeds[data.man_made]
      #|      else
      #|        if data.foot == 'yes' then
      #|          push_forward_speed = profile.walking_speed
      #|          if not data.implied_oneway then
      #|            push_backward_speed = profile.walking_speed
      #|          end
      #|        elseif data.foot_forward == 'yes' then
      #|          push_forward_speed = profile.walking_speed
      #|        elseif data.foot_backward == 'yes' then
      #|          push_backward_speed = profile.walking_speed
      #|        elseif data.way_type_allows_pushing then
      #|          push_forward_speed = profile.walking_speed
      #|          if not data.implied_oneway then
      #|            push_backward_speed = profile.walking_speed
      #|          end
      #|        end
      #|      end
      #|
      #|      if push_forward_speed and (result.forward_mode == mode.inaccessible or result.forward_speed == -1) then
      #|        result.forward_mode = mode.pushing_bike
      #|        result.forward_speed = push_forward_speed
      #|      end
      #|      if push_backward_speed and (result.backward_mode == mode.inaccessible or result.backward_speed == -1)then
      #|        result.backward_mode = mode.pushing_bike
      #|        result.backward_speed = push_backward_speed
      #|      end
      #|
      #|    end
      #|
      #|  end
      #|
      #|  -- dismount
      #|  if data.bicycle == "dismount" then
      #|    result.forward_mode = mode.pushing_bike
      #|    result.backward_mode = mode.pushing_bike
      #|    result.forward_speed = profile.walking_speed
      #|    result.backward_speed = profile.walking_speed
      #|  end
      #|end
      #|
      #|function safety_handler(profile,way,result,data)
      #|  -- convert duration into cyclability
      #|  if profile.properties.weight_name == 'cyclability' then
      #|    local safety_penalty = profile.unsafe_highway_list[data.highway] or 1.
      #|    local is_unsafe = safety_penalty < 1
      #|
      #|    -- primaries that are one ways are probably huge primaries where the lanes need to be separated
      #|    if is_unsafe and data.highway == 'primary' and not data.is_twoway then
      #|      safety_penalty = safety_penalty * 0.5
      #|    end
      #|    if is_unsafe and data.highway == 'secondary' and not data.is_twoway then
      #|      safety_penalty = safety_penalty * 0.6
      #|    end
      #|
      #|    local forward_is_unsafe = is_unsafe and not data.has_cycleway_forward
      #|    local backward_is_unsafe = is_unsafe and not data.has_cycleway_backward
      #|    local is_undesireable = data.highway == "service" and profile.service_penalties[data.service]
      #|    local forward_penalty = 1.
      #|    local backward_penalty = 1.
      #|    if forward_is_unsafe then
      #|      forward_penalty = math.min(forward_penalty, safety_penalty)
      #|    end
      #|    if backward_is_unsafe then
      #|       backward_penalty = math.min(backward_penalty, safety_penalty)
      #|    end
      #|
      #|    if is_undesireable then
      #|       forward_penalty = math.min(forward_penalty, profile.service_penalties[data.service])
      #|       backward_penalty = math.min(backward_penalty, profile.service_penalties[data.service])
      #|    end
      #|
      #|    if result.forward_speed > 0 then
      #|      -- convert from km/h to m/s
      #|      result.forward_rate = result.forward_speed / 3.6 * forward_penalty
      #|    end
      #|    if result.backward_speed > 0 then
      #|      -- convert from km/h to m/s
      #|      result.backward_rate = result.backward_speed / 3.6 * backward_penalty
      #|    end
      #|    if result.duration > 0 then
      #|      result.weight = result.duration / forward_penalty
      #|    end
      #|  end
      #|end
      #|
      #|
      #|
      #|function process_way(profile, way, result)
      #|  -- the initial filtering of ways based on presence of tags
      #|  -- affects processing times significantly, because all ways
      #|  -- have to be checked.
      #|  -- to increase performance, prefetching and initial tag check
      #|  -- is done directly instead of via a handler.
      #|
      #|  -- in general we should try to abort as soon as
      #|  -- possible if the way is not routable, to avoid doing
      #|  -- unnecessary work. this implies we should check things that
      #|  -- commonly forbids access early, and handle edge cases later.
      #|
      #|  -- data table for storing intermediate values during processing
      #|
      #|  local data = {
      #|    -- prefetch tags
      #|    highway = way:get_value_by_key('highway'),
      #|
      #|    route = nil,
      #|    man_made = nil,
      #|    railway = nil,
      #|    amenity = nil,
      #|    public_transport = nil,
      #|    bridge = nil,
      #|
      #|    access = nil,
      #|
      #|    junction = nil,
      #|    maxspeed = nil,
      #|    maxspeed_forward = nil,
      #|    maxspeed_backward = nil,
      #|    barrier = nil,
      #|    oneway = nil,
      #|    oneway_bicycle = nil,
      #|    cycleway = nil,
      #|    cycleway_left = nil,
      #|    cycleway_right = nil,
      #|    duration = nil,
      #|    service = nil,
      #|    foot = nil,
      #|    foot_forward = nil,
      #|    foot_backward = nil,
      #|    bicycle = nil,
      #|
      #|    way_type_allows_pushing = false,
      #|    has_cycleway_forward = false,
      #|    has_cycleway_backward = false,
      #|    is_twoway = true,
      #|    reverse = false,
      #|    implied_oneway = false
      #|  }
      #|
      #|  local handlers = Sequence {
      #|    -- set the default mode for this profile. if can be changed later
      #|    -- in case it turns we're e.g. on a ferry
      #|    WayHandlers.default_mode,
      #|
      #|    -- check various tags that could indicate that the way is not
      #|    -- routable. this includes things like status=impassable,
      #|    -- toll=yes and oneway=reversible
      #|    WayHandlers.blocked_ways,
      #|
      #|    -- our main handler
      #|    handle_bicycle_tags,
      #|
      #|    -- block ways whose cycleway is separately mapped (cycleway:*=separate),
      #|    -- unless bicycle access is explicitly whitelisted
      #|    handle_cycleway_separate,
      #|
      #|    -- compute speed taking into account way type, maxspeed tags, etc.
      #|    WayHandlers.surface,
      #|
      #|    -- apply vehicle-specific maximum speed cap (e.g., 21 km/h for recreational bikers)
      #|    WayHandlers.vehicle_speed_cap,
      #|
      #|    -- handle turn lanes and road classification, used for guidance
      #|    WayHandlers.classification,
      #|
      #|    -- handle allowed start/end modes
      #|    WayHandlers.startpoint,
      #|
      #|    -- handle roundabouts
      #|    WayHandlers.roundabouts,
      #|
      #|    -- set name, ref and pronunciation
      #|    WayHandlers.names,
      #|
      #|    -- set classes
      #|    WayHandlers.classes,
      #|
      #|    -- set weight properties of the way
      #|    WayHandlers.weights
      #|  }
      #|
      #|  WayHandlers.run(profile, way, result, data, handlers)
      #|end
      #|
      #|function process_turn(profile, turn)
      #|  -- compute turn penalty as angle^2, with a left/right bias
      #|  local normalized_angle = turn.angle / 90.0
      #|  if normalized_angle >= 0.0 then
      #|    turn.duration = normalized_angle * normalized_angle * profile.turn_penalty / profile.turn_bias
      #|  else
      #|    turn.duration = normalized_angle * normalized_angle * profile.turn_penalty * profile.turn_bias
      #|  end
      #|
      #|  if turn.is_u_turn then
      #|    turn.duration = turn.duration + profile.properties.u_turn_penalty
      #|  end
      #|
      #|  if turn.has_traffic_light then
      #|     turn.duration = turn.duration + profile.properties.traffic_signal_penalty
      #|  end
      #|  if profile.properties.weight_name == 'cyclability' then
      #|    turn.weight = turn.duration
      #|  end
      #|  if turn.source_mode == mode.cycling and turn.target_mode ~= mode.cycling then
      #|    turn.weight = turn.weight + profile.properties.mode_change_penalty
      #|  end
      #|end
      #|
      #|return {
      #|  setup = setup,
      #|  process_way = process_way,
      #|  process_node = process_node,
      #|  process_turn = process_turn
      #|}
      #|
    ),
  ),
  (
    "profiles/car.lua",
    (
      #|-- Car profile
      #|
      #|api_version = 4
      #|
      #|Set = require('lib/set')
      #|Sequence = require('lib/sequence')
      #|Handlers = require("lib/way_handlers")
      #|Relations = require("lib/relations")
      #|Obstacles = require("lib/obstacles")
      #|find_access_tag = require("lib/access").find_access_tag
      #|resolve_access = require("lib/access").resolve_access
      #|limit = require("lib/maxspeed").limit
      #|Utils = require("lib/utils")
      #|Measure = require("lib/measure")
      #|
      #|function setup()
      #|  return {
      #|    properties = {
      #|      max_speed_for_map_matching      = 180/3.6, -- 180kmph -> m/s
      #|      -- For routing based on duration, but weighted for preferring certain roads
      #|      weight_name                     = 'routability',
      #|      -- For shortest duration without penalties for accessibility
      #|      -- weight_name                     = 'duration',
      #|      -- For shortest distance without penalties for accessibility
      #|      -- weight_name                     = 'distance',
      #|      process_call_tagless_node      = false,
      #|      u_turn_penalty                 = 20,
      #|      continue_straight_at_waypoint  = true,
      #|      use_turn_restrictions          = true,
      #|      -- left_hand_driving is deliberately unset. Setting it either way forces
      #|      -- that side on every way the OSM tags and location data leave open;
      #|      -- leaving it unset lets the driving side index answer per way.
      #|    },
      #|
      #|    default_mode              = mode.driving,
      #|    default_speed             = 10,
      #|    oneway_handling           = true,
      #|    side_road_multiplier      = 0.8,
      #|    turn_penalty              = 7.5,
      #|    speed_reduction           = 0.8,
      #|    turn_bias                 = 1.075,
      #|    -- Seconds added to a turn that crosses oncoming traffic: a left turn where
      #|    -- traffic drives on the right, a right turn where it drives on the left.
      #|    -- Set to 0 to cost turns purely by turn_bias.
      #|    oncoming_turn_penalty     = 2.0,
      #|    cardinal_directions       = false,
      #|
      #|    -- Penalty multiplier for roads with no lane markings (lane_markings=no)
      #|    -- Applied to bidirectional roads to prefer roads with clear lane markings
      #|    lane_markings_penalty     = 0.75,
      #|
      #|    -- Penalty multiplier for the disadvantaged direction on ways tagged 'priority=forward'/'priority=backward'.
      #|    -- Applies to the per-direction rate (speed). A value < 1 reduces the disadvantaged
      #|    -- direction's rate which increases its routing weight (weight ≈ duration / rate).
      #|    -- This is applied to any way with a 'priority' tag; add an explicit width/lanes
      #|    -- guard if the penalty should only target narrow or single-lane roads.
      #|    priority_penalty          = 0.7,
      #|
      #|    -- Size of the vehicle, to be limited by physical restriction of the way
      #|    vehicle_height = 2.0, -- in meters, 2.0m is the height slightly above biggest SUVs
      #|    vehicle_width = 1.9, -- in meters, ways with narrow tag are considered narrower than 2.2m
      #|
      #|    -- Size of the vehicle, to be limited mostly by legal restriction of the way
      #|    vehicle_length = 4.8, -- in meters, 4.8m is the length of large or family car
      #|    vehicle_weight = 2000, -- in kilograms
      #|
      #|    -- Optional: upper limit for all speeds (e.g., 87 for trucks)
      #|    -- When set, no derived speed will exceed this value
      #|    -- When nil (default), no additional capping is applied
      #|    vehicle_max_speed = nil, -- in km/h
      #|
      #|    -- a list of suffixes to suppress in name change instructions. The suffixes also include common substrings of each other
      #|    suffix_list = {
      #|      'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW', 'North', 'South', 'West', 'East', 'Nor', 'Sou', 'We', 'Ea'
      #|    },
      #|
      #|    barrier_whitelist = Set {
      #|      'cattle_grid',
      #|      'border_control',
      #|      'toll_booth',
      #|      'sally_port',
      #|      'no',
      #|      'entrance',
      #|      'height_restrictor',
      #|      'arch'
      #|    },
      #|
      #|    access_tag_whitelist = Set {
      #|      'yes',
      #|      'motorcar',
      #|      'motor_vehicle',
      #|      'vehicle',
      #|      'permissive',
      #|      'designated',
      #|      'hov'
      #|    },
      #|
      #|    access_tag_blacklist = Set {
      #|      'no',
      #|      'agricultural',
      #|      'forestry',
      #|      'emergency',
      #|      'psv',
      #|      'taxi', -- sub class of psv
      #|      'share_taxi', -- sub class of psv
      #|      'minibus', -- sub class of psv
      #|      'bus', -- sub class of psv
      #|      'foot',
      #|      'emergency_vehicle',
      #|      'restricted',
      #|      'military',
      #|      'official',
      #|      'customers',
      #|      'private',
      #|      'delivery',
      #|      'destination',
      #|      'permit',
      #|      'residents'
      #|    },
      #|
      #|    -- tags disallow access to in combination with highway=service
      #|    service_access_tag_blacklist = Set {
      #|        'private'
      #|    },
      #|
      #|    restricted_access_tag_list = Set {
      #|      'private',
      #|      'delivery',
      #|      'destination',
      #|      'customers',
      #|      'permit',
      #|      'residents',
      #|      'unknown',
      #|    },
      #|
      #|    access_tags_hierarchy = Sequence {
      #|      'motorcar',
      #|      'motor_vehicle',
      #|      'vehicle',
      #|      'access'
      #|    },
      #|
      #|    service_tag_forbidden = Set {
      #|      'emergency_access'
      #|    },
      #|
      #|    restrictions = Sequence {
      #|      'motorcar',
      #|      'motor_vehicle',
      #|      'vehicle'
      #|    },
      #|
      #|    classes = Sequence {
      #|        'toll', 'motorway', 'ferry', 'restricted', 'tunnel'
      #|    },
      #|
      #|    -- classes to support for exclude flags
      #|    excludable = Sequence {
      #|        Set {'toll'},
      #|        Set {'motorway'},
      #|        Set {'ferry'}
      #|    },
      #|
      #|    avoid = Set {
      #|      'area',
      #|      -- 'toll',    -- uncomment this to avoid tolls
      #|      'reversible',
      #|      'impassable',
      #|      'hov_lanes',
      #|      'steps',
      #|      'construction',
      #|      'proposed'
      #|    },
      #|
      #|    speeds = Sequence {
      #|      highway = {
      #|        motorway        = 90,
      #|        motorway_link   = 45,
      #|        trunk           = 85,
      #|        trunk_link      = 40,
      #|        primary         = 65,
      #|        primary_link    = 30,
      #|        secondary       = 55,
      #|        secondary_link  = 25,
      #|        tertiary        = 40,
      #|        tertiary_link   = 20,
      #|        unclassified    = 25,
      #|        residential     = 25,
      #|        living_street   = 10,
      #|        service         = 15,
      #|        -- winter highway types (OSM highway=winter_road / highway=ice_road)
      #|        winter_road     = 20,
      #|        ice_road        = 15
      #|      }
      #|    },
      #|
      #|    service_penalties = {
      #|      alley             = 0.5,
      #|      parking           = 0.5,
      #|      parking_aisle     = 0.5,
      #|      driveway          = 0.5,
      #|      ["drive-through"] = 0.5,
      #|      ["drive-thru"] = 0.5
      #|    },
      #|
      #|    barrier_penalties = {
      #|      gate      = 60,
      #|      lift_gate = 60,
      #|    },
      #|
      #|    restricted_highway_whitelist = Set {
      #|      'motorway',
      #|      'motorway_link',
      #|      'trunk',
      #|      'trunk_link',
      #|      'primary',
      #|      'primary_link',
      #|      'secondary',
      #|      'secondary_link',
      #|      'tertiary',
      #|      'tertiary_link',
      #|      'residential',
      #|      'living_street',
      #|      'unclassified',
      #|      'service',
      #|      'winter_road',
      #|      'ice_road'
      #|    },
      #|
      #|    construction_whitelist = Set {
      #|      'no',
      #|      'widening',
      #|      'minor',
      #|    },
      #|
      #|    route_speeds = {
      #|      ferry = 5,
      #|      shuttle_train = 10
      #|    },
      #|
      #|    bridge_speeds = {
      #|      movable = 5
      #|    },
      #|
      #|    -- surface/trackype/smoothness
      #|    -- values were estimated from looking at the photos at the relevant wiki pages
      #|
      #|    -- max speed for surfaces
      #|    surface_speeds = {
      #|      asphalt = nil,    -- nil mean no limit. removing the line has the same effect
      #|      concrete = nil,
      #|      ["concrete:plates"] = nil,
      #|      ["concrete:lanes"] = nil,
      #|      paved = nil,
      #|
      #|      cement = 80,
      #|      compacted = 80,
      #|      fine_gravel = 80,
      #|
      #|      paving_stones = 60,
      #|      metal = 60,
      #|      bricks = 60,
      #|
      #|      grass = 40,
      #|      wood = 40,
      #|      sett = 40,
      #|      grass_paver = 40,
      #|      gravel = 40,
      #|      unpaved = 40,
      #|      ground = 40,
      #|      dirt = 40,
      #|      pebblestone = 40,
      #|      tartan = 40,
      #|
      #|      cobblestone = 30,
      #|      clay = 30,
      #|
      #|      earth = 20,
      #|      stone = 20,
      #|      rocky = 20,
      #|      sand = 20,
      #|
      #|      laterite = 15,
      #|
      #|      mud = 10,
      #|
      #|      -- winter surfaces (OSM surface=ice / surface=snow)
      #|      ice  = 20,
      #|      snow = 30
      #|    },
      #|
      #|    -- max speed for tracktypes
      #|    tracktype_speeds = {
      #|      grade1 =  60,
      #|      grade2 =  40,
      #|      grade3 =  30,
      #|      grade4 =  25,
      #|      grade5 =  20
      #|    },
      #|
      #|    -- max speed for smoothnesses
      #|    smoothness_speeds = {
      #|      intermediate    =  80,
      #|      bad             =  40,
      #|      very_bad        =  20,
      #|      horrible        =  10,
      #|      very_horrible   =  5,
      #|      impassable      =  0
      #|    },
      #|
      #|    -- http://wiki.openstreetmap.org/wiki/Speed_limits
      #|    maxspeed_table_default = {
      #|      urban = 50,
      #|      rural = 90,
      #|      trunk = 110,
      #|      motorway = 130
      #|    },
      #|
      #|    -- List only exceptions
      #|    maxspeed_table = {
      #|      ["at:rural"] = 100,
      #|      ["at:trunk"] = 100,
      #|      ["ar:urban"] = 40,
      #|      ["ar:rural"] = 110,      
      #|      ["be:motorway"] = 120,
      #|      ["be-bru:rural"] = 70,
      #|      ["be-bru:urban"] = 30,
      #|      ["be-vlg:rural"] = 70,
      #|      ["bg:motorway"] = 140,
      #|      ["by:urban"] = 60,
      #|      ["by:motorway"] = 110,
      #|      ["ca-on:rural"] = 80,
      #|      ["ch:rural"] = 80,
      #|      ["ch:trunk"] = 100,
      #|      ["ch:motorway"] = 120,
      #|      ["de:living_street"] = 7,
      #|      ["de:rural"] = 100,
      #|      ["de:motorway"] = 0,
      #|      ["dk:rural"] = 80,
      #|      ["es:trunk"] = 90,
      #|      ["fr:rural"] = 80,
      #|      ["gb:nsl_single"] = (60*1609)/1000,
      #|      ["gb:nsl_dual"] = (70*1609)/1000,
      #|      ["gb:motorway"] = (70*1609)/1000,
      #|      ["lv:living_street"] = 20,
      #|      ["nl:rural"] = 80,
      #|      ["nl:trunk"] = 100,
      #|      ['no:rural'] = 80,
      #|      ['no:motorway'] = 110,
      #|      ['ph:urban'] = 40,
      #|      ['ph:rural'] = 80,
      #|      ['ph:motorway'] = 100,
      #|      ['pl:rural'] = 100,
      #|      ['pl:expressway'] = 120,
      #|      ['pl:motorway'] = 140,
      #|      ["ro:trunk"] = 100,
      #|      ["ru:living_street"] = 20,
      #|      ["ru:urban"] = 60,
      #|      ["ru:motorway"] = 110,
      #|      ["uk:nsl_single"] = (60*1609)/1000,
      #|      ["uk:nsl_dual"] = (70*1609)/1000,
      #|      ["uk:motorway"] = (70*1609)/1000,
      #|      ['za:urban'] = 60,
      #|      ['za:rural'] = 100,
      #|      ["none"] = 140
      #|    },
      #|
      #|    relation_types = Sequence {
      #|      "route"
      #|    },
      #|
      #|    -- classify highway tags when necessary for turn weights
      #|    highway_turn_classification = {
      #|    },
      #|
      #|    -- classify access tags when necessary for turn weights
      #|    access_turn_classification = {
      #|    }
      #|  }
      #|end
      #|
      #|function process_node(profile, node, result, relations)
      #|  -- parse access and barrier tags
      #|  local access = resolve_access(find_access_tag(node, profile.access_tags_hierarchy), profile)
      #|  if access then
      #|    if profile.access_tag_blacklist[access] and not profile.restricted_access_tag_list[access] then
      #|      obstacle_map:add(node, Obstacle.new(obstacle_type.barrier))
      #|    end
      #|  else
      #|    local barrier = node:get_value_by_key("barrier")
      #|    if barrier then
      #|      --  check height restriction barriers
      #|      local restricted_by_height = false
      #|      if barrier == 'height_restrictor' then
      #|         local maxheight = Measure.get_max_height(node:get_value_by_key("maxheight"), node)
      #|         restricted_by_height = maxheight and maxheight < profile.vehicle_height
      #|      end
      #|
      #|      --  make an exception for rising bollard barriers
      #|      local bollard = node:get_value_by_key("bollard")
      #|      local rising_bollard = bollard and "rising" == bollard
      #|
      #|      -- make an exception for lowered/flat barrier=kerb
      #|      -- and incorrect tagging of highway crossing kerb as highway barrier
      #|      local kerb = node:get_value_by_key("kerb")
      #|      local highway = node:get_value_by_key("highway")
      #|      local flat_kerb = kerb and ("lowered" == kerb or "flush" == kerb)
      #|      local highway_crossing_kerb = barrier == "kerb" and highway and highway == "crossing"
      #|
      #|      -- make an exception for fence with sensory=audible/audio (virtual livestock fences)
      #|      local sensory = node:get_value_by_key("sensory")
      #|      local audible_fence = barrier == "fence" and sensory and (sensory == "audible" or sensory == "audio")
      #|
      #|      -- check if barrier has a configurable penalty (e.g., gates)
      #|      local barrier_penalty = profile.barrier_penalties[barrier]
      #|
      #|      if not profile.barrier_whitelist[barrier]
      #|                and not rising_bollard
      #|                and not flat_kerb
      #|                and not highway_crossing_kerb
      #|                and not audible_fence
      #|                and not barrier_penalty
      #|                or restricted_by_height then
      #|        obstacle_map:add(node, Obstacle.new(obstacle_type.barrier))
      #|      end
      #|
      #|      -- apply configurable penalty to gates/lift_gates
      #|      if barrier_penalty then
      #|        obstacle_map:add(node, Obstacle.new(obstacle_type.gate,
      #|                                            obstacle_direction.both, barrier_penalty, 0))
      #|      end
      #|    end
      #|  end
      #|
      #|  Obstacles.process_node(profile, node)
      #|end
      #|
      #|function process_way(profile, way, result, relations)
      #|  -- the intial filtering of ways based on presence of tags
      #|  -- affects processing times significantly, because all ways
      #|  -- have to be checked.
      #|  -- to increase performance, prefetching and intial tag check
      #|  -- is done in directly instead of via a handler.
      #|
      #|  -- in general we should  try to abort as soon as
      #|  -- possible if the way is not routable, to avoid doing
      #|  -- unnecessary work. this implies we should check things that
      #|  -- commonly forbids access early, and handle edge cases later.
      #|
      #|  -- data table for storing intermediate values during processing
      #|  local data = {
      #|    -- prefetch tags
      #|    highway = way:get_value_by_key('highway'),
      #|    bridge = way:get_value_by_key('bridge'),
      #|    route = way:get_value_by_key('route')
      #|  }
      #|
      #|  -- perform an quick initial check and abort if the way is
      #|  -- obviously not routable.
      #|  -- highway or route tags must be in data table, bridge is optional
      #|  if (not data.highway or data.highway == '') and
      #|  (not data.route or data.route == '')
      #|  then
      #|    return
      #|  end
      #|
      #|  handlers = Sequence {
      #|    -- set the default mode for this profile. if can be changed later
      #|    -- in case it turns we're e.g. on a ferry
      #|    WayHandlers.default_mode,
      #|
      #|    -- check various tags that could indicate that the way is not
      #|    -- routable. this includes things like status=impassable,
      #|    -- toll=yes and oneway=reversible
      #|    WayHandlers.blocked_ways,
      #|    WayHandlers.avoid_ways,
      #|    WayHandlers.handle_height,
      #|    WayHandlers.handle_width,
      #|    WayHandlers.handle_length,
      #|    WayHandlers.handle_weight,
      #|
      #|    -- determine access status by checking our hierarchy of
      #|    -- access tags, e.g: motorcar, motor_vehicle, vehicle
      #|    WayHandlers.access,
      #|
      #|    -- check whether forward/backward directions are routable
      #|    WayHandlers.oneway,
      #|
      #|    -- check a road's destination
      #|    WayHandlers.destinations,
      #|
      #|    -- check whether we're using a special transport mode
      #|    WayHandlers.ferries,
      #|    WayHandlers.movables,
      #|
      #|    -- handle service road restrictions
      #|    WayHandlers.service,
      #|
      #|    -- handle hov
      #|    WayHandlers.hov,
      #|
      #|    -- compute speed taking into account way type, maxspeed tags, etc.
      #|    WayHandlers.speed,
      #|    WayHandlers.maxspeed,
      #|    WayHandlers.surface,
      #|
      #|    -- apply vehicle-specific maximum speed cap before calculating rates
      #|    WayHandlers.vehicle_speed_cap,
      #|
      #|    WayHandlers.penalties,
      #|
      #|    -- compute class labels
      #|    WayHandlers.classes,
      #|
      #|    -- handle turn lanes and road classification, used for guidance
      #|    WayHandlers.turn_lanes,
      #|    WayHandlers.classification,
      #|
      #|    -- handle various other flags
      #|    WayHandlers.roundabouts,
      #|    WayHandlers.startpoint,
      #|    WayHandlers.driving_side,
      #|
      #|    -- set name, ref and pronunciation
      #|    WayHandlers.names,
      #|
      #|    -- set weight properties of the way
      #|    WayHandlers.weights,
      #|
      #|    -- set classification of ways relevant for turns
      #|    WayHandlers.way_classification_for_turn
      #|  }
      #|
      #|  WayHandlers.run(profile, way, result, data, handlers, relations)
      #|
      #|  if profile.cardinal_directions then
      #|      Relations.process_way_refs(way, relations, result)
      #|  end
      #|end
      #|
      #|function process_turn(profile, turn)
      #|  -- Use a sigmoid function to return a penalty that maxes out at turn_penalty
      #|  -- over the space of 0-180 degrees.  Values here were chosen by fitting
      #|  -- the function to some turn penalty samples from real driving.
      #|  local turn_penalty = profile.turn_penalty
      #|  local turn_bias = turn.is_left_hand_driving and 1. / profile.turn_bias or profile.turn_bias
      #|
      #|  for _, obs in pairs(obstacle_map:get(turn.from, turn.via)) do
      #|    -- disregard a minor stop if entering by the major road
      #|    -- rationale: if a stop sign is tagged at the center of the intersection with stop=minor
      #|    -- it should only penalize the minor roads entering the intersection
      #|    if obs.type == obstacle_type.stop_minor and not Obstacles.entering_by_minor_road(turn) then
      #|        goto skip
      #|    end
      #|    -- heuristic to infer the direction of a stop without an explicit direction tag
      #|    -- rationale: a stop sign should not be placed farther than 20m from the intersection
      #|    if turn.number_of_roads == 2
      #|        and obs.type == obstacle_type.stop
      #|        and obs.direction == obstacle_direction.none
      #|        and turn.source_road.distance < 20
      #|        and turn.target_road.distance > 20 then
      #|            goto skip
      #|    end
      #|    turn.duration = turn.duration + obs.duration
      #|    ::skip::
      #|  end
      #|
      #|  if turn.number_of_roads > 2 or turn.source_mode ~= turn.target_mode or turn.is_u_turn then
      #|    if turn.angle >= 0 then
      #|      turn.duration = turn.duration + turn_penalty / (1 + math.exp( -((13 / turn_bias) *  turn.angle/180 - 6.5*turn_bias)))
      #|    else
      #|      turn.duration = turn.duration + turn_penalty / (1 + math.exp( -((13 * turn_bias) * -turn.angle/180 - 6.5/turn_bias)))
      #|    end
      #|
      #|    -- A turn across oncoming traffic waits for a gap, a turn away from it does
      #|    -- not. turn_bias already leans that way, but it spends itself on the shape
      #|    -- of the sigmoid, so its effect peaks near 90 degrees and fades to almost
      #|    -- nothing at the sharp end, where both branches saturate at turn_penalty.
      #|    -- This term does not fade there.
      #|    --
      #|    -- It only applies where there is oncoming traffic to cross. That means a
      #|    -- real junction, since number_of_roads is also 2 for a mode change or a
      #|    -- compressed obstacle node and charging those would tax every ferry
      #|    -- boarding, and it means neither leg is a roundabout, where traffic runs
      #|    -- one way and going around is a series of turns against nothing. Within a
      #|    -- junction it tapers with the same sigmoid shape as the turn penalty, so a
      #|    -- near-straight manoeuvre pays almost nothing and there is no cliff at the
      #|    -- point where a bend becomes a turn. U-turns are excluded because
      #|    -- u_turn_penalty already pays for crossing traffic through 180 degrees.
      #|    local crosses_oncoming
      #|    if turn.is_left_hand_driving then
      #|      crosses_oncoming = turn.angle > 0
      #|    else
      #|      crosses_oncoming = turn.angle < 0
      #|    end
      #|
      #|    if crosses_oncoming and not turn.is_u_turn and turn.number_of_roads > 2
      #|       and not turn.source_is_roundabout and not turn.target_is_roundabout then
      #|      local sharpness = 1 / (1 + math.exp( -(13 * math.abs(turn.angle)/180 - 3.25)))
      #|      turn.duration = turn.duration + profile.oncoming_turn_penalty * sharpness
      #|    end
      #|
      #|    if turn.is_u_turn then
      #|      turn.duration = turn.duration + profile.properties.u_turn_penalty
      #|    end
      #|  end
      #|
      #|  -- for distance based routing we don't want to have penalties based on turn angle
      #|  if profile.properties.weight_name == 'distance' then
      #|     turn.weight = 0
      #|  else
      #|     turn.weight = turn.duration
      #|  end
      #|
      #|  if profile.properties.weight_name == 'routability' then
      #|      -- penalize turns from non-local access only segments onto local access only tags
      #|      if not turn.source_restricted and turn.target_restricted then
      #|          turn.weight = constants.max_turn_weight
      #|      end
      #|  end
      #|end
      #|
      #|return {
      #|  setup = setup,
      #|  process_way = process_way,
      #|  process_node = process_node,
      #|  process_turn = process_turn
      #|}
      #|
    ),
  ),
  (
    "profiles/debug_example.lua",
    (
      #|--
      #|-- Example of how to use debug.lua to debug profiles in a pure lua environment.
      #|-- It makes it easy to manually set tags, run the way processing and check the result.
      #|--
      #|-- To use, make a copy of this file and gitignore your copy. (If you use the name ndebug.lua,
      #|-- it's already gitignored.)
      #|-- 
      #|-- You run your copy via the lua command line:
      #|--    > cd profiles
      #|--    > lua5.1 debug.lua
      #|--
      #|-- You can then modify the input tags and rerun the file to check the output.
      #|--
      #|-- TODO: there are a few helper methods that are implemented in C++, which are currently
      #|-- just mocked as empty methods in LUA. Tag processing that uses these helpers will
      #|-- not yet work correctly in this pure LUA debugging environment.
      #|
      #|
      #|-- for better printing
      #|local pprint = require('lib/pprint')
      #|
      #|-- require the debug tool
      #|local Debug = require('lib/profile_debugger')
      #|
      #|-- load the profile we want to debug
      #|Debug.load_profile('foot') 
      #|
      #|-- define some input tags. they would normally by extracted from OSM data,
      #|-- but here we can set them manually which makes debugging the profile eaiser
      #|
      #|local way = {
      #|  highway = 'primary',
      #|  name = 'Magnolia Boulevard',
      #|  ["access:forward"] = 'no'
      #|}
      #|
      #|-- output will go here
      #|local result = {}
      #|
      #|-- call the way function
      #|Debug.process_way(way,result)
      #|
      #|-- print input and output
      #|pprint(way)
      #|print("=>")
      #|pprint(result)
      #|print("\n")
      #|
      #|-- report what tags where fetched, and how many times 
      #|Debug.report_tag_fetches()
      #|
    ),
  ),
  (
    "profiles/debug_way.lua",
    (
      #|--
      #|-- Fetch a way from the OpenStreetMap API and run the given profile over it.
      #|--
      #|-- You'll need to install xml2lua first (may require admin privileges):
      #|--    > luarocks install xml2lua
      #|--
      #|-- You may also need to install luasec and luasocket if you don't have them already.
      #|--
      #|-- Then to test way 2606296 using the foot profile:
      #|--    > lua debug_way.lua foot 2606296
      #|--
      #|
      #|-- initialise libraries
      #|local pprint = require('lib/pprint')
      #|local Debug = require('lib/profile_debugger')
      #|local xml2lua = require('xml2lua')
      #|local handler = require('xmlhandler.tree')
      #|local https = require('ssl.https')
      #|
      #|-- load the profile
      #|Debug.load_profile(arg[1])
      #|
      #|-- load way from the OSM API
      #|local url = 'https://api.openstreetmap.org/api/0.6/way/'..arg[2]
      #|local body, statusCode, headers, statusText = https.request(url)
      #|
      #|-- parse way tags
      #|local parser = xml2lua.parser(handler)
      #|parser:parse(body)
      #|
      #|-- convert XML-flavoured table to a simple k/v table
      #|local way = {}
      #|for i, p in pairs(handler.root.osm.way.tag) do
      #|  way[p._attr.k] = p._attr.v
      #|end
      #|
      #|-- call the way function
      #|local result = {}
      #|Debug.process_way(way,result)
      #|
      #|-- print input and output
      #|pprint(way)
      #|print("=>")
      #|pprint(result)
      #|
    ),
  ),
  (
    "profiles/examples/postgis.lua",
    (
      #|
      #|-- This example shows how to query external data stored in PostGIS when processing ways.
      #|
      #|-- This profile assumes that OSM data has been imported to PostGIS using imposm to a db
      #|-- with the name 'imposm', the default user and no password. It assumes  areas with
      #|-- landusage=* was imported to the table osm_landusages, containting the columns type and area.
      #|-- Seee http://imposm.org/ for more info on imposm.
      #|-- Other tools for importing OSM data to PostGIS include osm2pgsql and osmosis.
      #|
      #|-- It uses the PostGIS function ST_DWithin() to find areas tagged with landuse=industrial
      #|-- that are within 100 meters of the way.
      #|-- It then slows down the routing depending on the number and size of the industrial area.
      #|
      #|-- The end result is that routes will tend to avoid industrial area. Passing through
      #|-- industrial areas is still possible, it's just slower, and thus avoided if a reasonable
      #|-- alternative is found.
      #|
      #|-- We use the osm id as the key when querying PostGIS. Be sure to add an index to the colunn
      #|-- containing the osm id (osm_id in this case), otherwise you will suffer form very
      #|-- bad performance. You should also have spatial indexes on the relevant gemoetry columns.
      #|
      #|-- More info about using SQL form LUA can be found at http://www.keplerproject.org/luasql/
      #|
      #|-- Happy routing!
      #|
      #|
      #|-- Open PostGIS connection
      #|lua_sql = require "luasql.postgres"           -- we will connect to a postgresql database
      #|sql_env = assert( lua_sql.postgres() )
      #|sql_con = assert( sql_env:connect("imposm") ) -- you can add db user/password here if needed
      #|print("PostGIS connection opened")
      #|
      #|-- these settings are read directly by osrm
      #|take_minimum_of_speeds   = true
      #|obey_oneway             = true
      #|use_restrictions         = true
      #|ignore_areas             = true  -- future feature
      #|traffic_signal_penalty   = 7      -- seconds
      #|
      #|-- nodes processing, called from OSRM
      #|function node_function(node)
      #|  return 1
      #|end
      #|
      #|-- ways processing, called from OSRM
      #|function way_function (way, result)
      #|  -- only route on ways with highway=*
      #|  local highway = way.tags:Find("highway")
      #|  if (not highway or highway=='') then
      #|    return 0
      #|  end
      #|
      #|  -- Query PostGIS for industrial areas close to the way, then group by way and sum the areas.
      #|  -- We take the square root of the area to get a estimate of the length of the side of the area, 
      #|  -- and thus a rough guess of how far we might be travelling along the area. 
      #|
      #|  local sql_query = " " ..
      #|    "SELECT SUM(SQRT(area.area)) AS val " ..
      #|    "FROM osm_ways way " ..
      #|    "LEFT JOIN osm_landusages area ON ST_DWithin(way.geometry, area.geometry, 100) " ..
      #|    "WHERE area.type IN ('industrial') AND way.osm_id=" .. way:id() .. " " ..
      #|    "GROUP BY way.id"
      #|
      #|  local cursor = assert( sql_con:execute(sql_query) )   -- execute querty
      #|  local row = cursor:fetch( {}, "a" )                   -- fetch first (and only) row
      #|  result.forward_speed = 20.0                           -- default speed
      #|  result.forward_mode = 1
      #|  if row then
      #|    local val = tonumber(row.val)                       -- read 'val' from row
      #|    if val > 10 then
      #|      -- reduce speed by amount of industry close by
      #|      result.forward_speed = way.forward_speed / math.log10( val )
      #|    end
      #|  end
      #|  cursor:close()                                        -- done with this query
      #|
      #|  -- set other required info for this way
      #|  result.name = way.get_value_by_key("name")
      #|  return 1
      #|end
      #|
    ),
  ),
  (
    "profiles/foot.lua",
    (
      #|-- Foot profile
      #|
      #|api_version = 4
      #|
      #|Set = require('lib/set')
      #|Sequence = require('lib/sequence')
      #|Handlers = require("lib/way_handlers")
      #|find_access_tag = require("lib/access").find_access_tag
      #|
      #|-- Walking paths across the interior of open areas such as plazas and squares.
      #|-- Off by default: it makes extraction slower and the generated ways are
      #|-- synthetic, so it is opted into rather than assumed. Set this to true, or set
      #|-- the global before requiring this profile the way profiles/foot_area.lua does.
      #|-- See docs/areas.md.
      #|local enable_area_meshing = enable_area_meshing or false
      #|
      #|-- How much of a plaza's outline is shape and how much is drawing. A vertex whose
      #|-- triangle with its two neighbours covers less than this many square metres is
      #|-- dropped at extraction, by Visvalingam-Whyatt. An OSM plaza is drawn to be looked
      #|-- at -- Ile-de-France has one with a node every 30 cm -- and every vertex is paid
      #|-- for again on each query that snaps into the area. Entry points are never dropped.
      #|-- Set to 0 to keep the outline exactly as drawn. See docs/areas.md.
      #|local area_simplify_threshold = area_simplify_threshold or 1.0
      #|
      #|function setup()
      #|  local walking_speed = 5
      #|
      #|  if enable_area_meshing then
      #|    area_manager:init('visgraph+dijkstra')
      #|  end
      #|
      #|  return {
      #|    properties = {
      #|      weight_name                   = 'duration',
      #|      max_speed_for_map_matching    = 40/3.6, -- kmph -> m/s
      #|      call_tagless_node_function    = false,
      #|      traffic_signal_penalty        = 2,
      #|      u_turn_penalty                = 2,
      #|      continue_straight_at_waypoint = false,
      #|      use_turn_restrictions         = false,
      #|      -- preserve short road crossings for pedestrian safety analysis
      #|      max_collapse_distance         = 10,
      #|      area_simplify_threshold       = enable_area_meshing and area_simplify_threshold or 0,
      #|    },
      #|
      #|    default_mode            = mode.walking,
      #|    default_speed           = walking_speed,
      #|    oneway_handling         = 'specific',     -- respect 'oneway:foot' but not 'oneway'
      #|
      #|    barrier_blacklist = Set {
      #|      'yes',
      #|      'wall',
      #|      'fence'
      #|    },
      #|
      #|    access_tag_whitelist = Set {
      #|      'yes',
      #|      'foot',
      #|      'permissive',
      #|      'designated'
      #|    },
      #|
      #|    access_tag_blacklist = Set {
      #|      'no',
      #|      'agricultural',
      #|      'forestry',
      #|      'private',
      #|      'delivery',
      #|      -- When a way is tagged with `foot=use_sidepath` a parallel way suitable
      #|      -- for pedestrians is mapped and must be used instead (by law in some
      #|      -- countries). For purposes of routing pedestrians, this value should be
      #|      -- treated as 'no access for pedestrians'.
      #|      'use_sidepath',
      #|    },
      #|
      #|    restricted_access_tag_list = Set { },
      #|
      #|    restricted_highway_whitelist = Set { },
      #|
      #|    construction_whitelist = Set {},
      #|
      #|    access_tags_hierarchy = Sequence {
      #|      'foot',
      #|      'access'
      #|    },
      #|
      #|    -- tags disallow access to in combination with highway=service
      #|    service_access_tag_blacklist = Set { },
      #|
      #|    restrictions = Sequence {
      #|      'foot'
      #|    },
      #|
      #|    -- list of suffixes to suppress in name change instructions
      #|    suffix_list = Set {
      #|      'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW', 'North', 'South', 'West', 'East'
      #|    },
      #|
      #|    avoid = Set {
      #|      'impassable',
      #|      'proposed',
      #|      'motorroad'
      #|    },
      #|
      #|    speeds = Sequence {
      #|      highway = {
      #|        primary         = walking_speed,
      #|        primary_link    = walking_speed,
      #|        secondary       = walking_speed,
      #|        secondary_link  = walking_speed,
      #|        tertiary        = walking_speed,
      #|        tertiary_link   = walking_speed,
      #|        unclassified    = walking_speed,
      #|        residential     = walking_speed,
      #|        living_street   = walking_speed,
      #|        service         = walking_speed,
      #|        track           = walking_speed,
      #|        path            = walking_speed,
      #|        steps           = walking_speed,
      #|        pedestrian      = walking_speed,
      #|        platform        = walking_speed,
      #|        footway         = walking_speed,
      #|        pier            = walking_speed,
      #|      },
      #|
      #|      railway = {
      #|        platform        = walking_speed
      #|      },
      #|
      #|      amenity = {
      #|        parking         = walking_speed,
      #|        parking_entrance= walking_speed
      #|      },
      #|
      #|      man_made = {
      #|        pier            = walking_speed
      #|      }
      #|    },
      #|
      #|    route_speeds = {
      #|      ferry = 5
      #|    },
      #|
      #|    bridge_speeds = {
      #|    },
      #|
      #|    surface_speeds = {
      #|      fine_gravel =   walking_speed*0.75,
      #|      gravel =        walking_speed*0.75,
      #|      pebblestone =   walking_speed*0.75,
      #|      mud =           walking_speed*0.5,
      #|      sand =          walking_speed*0.5
      #|    },
      #|
      #|    tracktype_speeds = {
      #|    },
      #|
      #|    smoothness_speeds = {
      #|    }
      #|  }
      #|end
      #|
      #|function process_node(profile, node, result, relations)
      #|  -- parse access and barrier tags
      #|  local access = find_access_tag(node, profile.access_tags_hierarchy)
      #|  if access then
      #|    if profile.access_tag_blacklist[access] then
      #|      result.barrier = true
      #|    end
      #|  else
      #|    local barrier = node:get_value_by_key("barrier")
      #|    if barrier then
      #|      --  make an exception for rising bollard barriers
      #|      local bollard = node:get_value_by_key("bollard")
      #|      local rising_bollard = bollard and "rising" == bollard
      #|
      #|      -- make an exception for fence with sensory=audible/audio (virtual livestock fences)
      #|      local sensory = node:get_value_by_key("sensory")
      #|      local audible_fence = barrier == "fence" and sensory and (sensory == "audible" or sensory == "audio")
      #|
      #|      if profile.barrier_blacklist[barrier] and not rising_bollard and not audible_fence then
      #|        result.barrier = true
      #|      end
      #|    end
      #|  end
      #|
      #|  -- check if node is a traffic light
      #|  local tag = node:get_value_by_key("highway")
      #|  if "traffic_signals" == tag then
      #|    -- Direction should only apply to vehicles
      #|    result.traffic_lights = true
      #|  end
      #|end
      #|
      #|-- Block ways where the sidewalk is mapped as a separate parallel way.
      #|-- Tags like `sidewalk=separate`, `sidewalk:both=separate`, or
      #|-- `sidewalk:left/right=separate` indicate that the pedestrian path is
      #|-- already captured by a distinct OSM way, so routing along this
      #|-- carriageway would duplicate it. Explicit `foot=yes/permissive/designated`
      #|-- can still override this inference.
      #|local function handle_sidewalk_separate(profile, way, result, data)
      #|  local sidewalk = way:get_value_by_key('sidewalk')
      #|  local sidewalk_both = way:get_value_by_key('sidewalk:both')
      #|  local sidewalk_left = way:get_value_by_key('sidewalk:left')
      #|  local sidewalk_right = way:get_value_by_key('sidewalk:right')
      #|
      #|  if sidewalk ~= 'separate' and sidewalk_both ~= 'separate'
      #|      and sidewalk_left ~= 'separate' and sidewalk_right ~= 'separate' then
      #|    return
      #|  end
      #|
      #|  -- An explicit non-blacklisted foot access tag (e.g. foot=yes/permissive/destination)
      #|  -- overrides the sidewalk inference for each direction independently.
      #|  if not (data.forward_access and not profile.access_tag_blacklist[data.forward_access]) then
      #|    result.forward_mode = mode.inaccessible
      #|  end
      #|  if not (data.backward_access and not profile.access_tag_blacklist[data.backward_access]) then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|
      #|  if result.forward_mode == mode.inaccessible and result.backward_mode == mode.inaccessible then
      #|    return false
      #|  end
      #|end
      #|
      #|-- main entry point for processsing a way
      #|function process_way(profile, way, result, relations)
      #|  -- the intial filtering of ways based on presence of tags
      #|  -- affects processing times significantly, because all ways
      #|  -- have to be checked.
      #|  -- to increase performance, prefetching and intial tag check
      #|  -- is done in directly instead of via a handler.
      #|
      #|  -- in general we should  try to abort as soon as
      #|  -- possible if the way is not routable, to avoid doing
      #|  -- unnecessary work. this implies we should check things that
      #|  -- commonly forbids access early, and handle edge cases later.
      #|
      #|  -- data table for storing intermediate values during processing
      #|  local data = {
      #|    -- prefetch tags
      #|    highway = way:get_value_by_key('highway'),
      #|    bridge = way:get_value_by_key('bridge'),
      #|    route = way:get_value_by_key('route'),
      #|    man_made = way:get_value_by_key('man_made'),
      #|    railway = way:get_value_by_key('railway'),
      #|    platform = way:get_value_by_key('platform'),
      #|    amenity = way:get_value_by_key('amenity'),
      #|    public_transport = way:get_value_by_key('public_transport')
      #|  }
      #|
      #|  -- perform an quick initial check and abort if the way is
      #|  -- obviously not routable. here we require at least one
      #|  -- of the prefetched tags to be present, ie. the data table
      #|  -- cannot be empty
      #|  if next(data) == nil then     -- is the data table empty?
      #|    return
      #|  end
      #|
      #|  -- Hand the area to the mesher instead of routing along its outline.
      #|  if enable_area_meshing and data.highway == 'pedestrian' and way:has_true_tag('area') then
      #|    area_manager:way(way)
      #|    return
      #|  end
      #|
      #|  local handlers = Sequence {
      #|    -- set the default mode for this profile. if can be changed later
      #|    -- in case it turns we're e.g. on a ferry
      #|    WayHandlers.default_mode,
      #|
      #|    -- check various tags that could indicate that the way is not
      #|    -- routable. this includes things like status=impassable,
      #|    -- toll=yes and oneway=reversible
      #|    WayHandlers.blocked_ways,
      #|
      #|    -- determine access status by checking our hierarchy of
      #|    -- access tags, e.g: motorcar, motor_vehicle, vehicle
      #|    WayHandlers.access,
      #|
      #|    -- block ways whose sidewalk is separately mapped (sidewalk:*=separate),
      #|    -- unless foot access is explicitly whitelisted
      #|    handle_sidewalk_separate,
      #|
      #|    -- check whether forward/backward directons are routable
      #|    WayHandlers.oneway,
      #|
      #|    -- check whether forward/backward directons are routable
      #|    WayHandlers.destinations,
      #|
      #|    -- check whether we're using a special transport mode
      #|    WayHandlers.ferries,
      #|    WayHandlers.movables,
      #|
      #|    -- compute speed taking into account way type, maxspeed tags, etc.
      #|    WayHandlers.speed,
      #|    WayHandlers.surface,
      #|
      #|    -- handle conveying tag on escalators and moving walkways
      #|    WayHandlers.conveying,
      #|
      #|    -- handle turn lanes and road classification, used for guidance
      #|    WayHandlers.classification,
      #|
      #|    -- handle various other flags
      #|    WayHandlers.roundabouts,
      #|    WayHandlers.startpoint,
      #|
      #|    -- set name, ref and pronunciation
      #|    WayHandlers.names,
      #|
      #|    -- set weight properties of the way
      #|    WayHandlers.weights
      #|  }
      #|
      #|  WayHandlers.run(profile, way, result, data, handlers)
      #|end
      #|
      #|-- Plazas mapped as multipolygon relations rather than closed ways.
      #|function process_relation(profile, relation)
      #|  if enable_area_meshing and relation:has_tag('type', 'multipolygon')
      #|     and relation:has_tag('highway', 'pedestrian') then
      #|    area_manager:relation(relation)
      #|  end
      #|end
      #|
      #|function process_turn (profile, turn)
      #|  turn.duration = 0.
      #|
      #|  if turn.is_u_turn then
      #|     turn.duration = turn.duration + profile.properties.u_turn_penalty
      #|  end
      #|
      #|  if turn.has_traffic_light then
      #|     turn.duration = profile.properties.traffic_signal_penalty
      #|  end
      #|  if profile.properties.weight_name == 'routability' then
      #|      -- penalize turns from non-local access only segments onto local access only tags
      #|      if not turn.source_restricted and turn.target_restricted then
      #|          turn.weight = turn.weight + 3000
      #|      end
      #|  end
      #|end
      #|
      #|return {
      #|  setup = setup,
      #|  process_way =  process_way,
      #|  process_node = process_node,
      #|  process_turn = process_turn,
      #|  process_relation = process_relation
      #|}
      #|
    ),
  ),
  (
    "profiles/foot_area.lua",
    (
      #|-- Foot profile with walking paths across open areas enabled.
      #|--
      #|-- Everything else comes from foot.lua. This file only flips the opt-in switch,
      #|-- so the two profiles cannot drift apart the way they did while this was a
      #|-- separate copy. See docs/areas.md.
      #|
      #|enable_area_meshing = true
      #|
      #|return require('foot')
      #|
    ),
  ),
  (
    "profiles/lib/access.lua",
    (
      #|local ipairs = ipairs
      #|
      #|local Access = {}
      #|
      #|function Access.find_access_tag(source,access_tags_hierarchy)
      #|    for i,v in ipairs(access_tags_hierarchy) do
      #|        local tag = source:get_value_by_key(v)
      #|        if tag then
      #|            return tag
      #|        end
      #|    end
      #|    return nil
      #|end
      #|
      #|function Access.classify_access(value, profile)
      #|    if profile.access_tag_whitelist[value] then return 3 end
      #|    if profile.restricted_access_tag_list[value] then return 2 end
      #|    if profile.access_tag_blacklist[value] then return 1 end
      #|    return 0
      #|end
      #|
      #|function Access.resolve_access(value, profile)
      #|    if not value then return nil end
      #|    if not value:find(';') then return value end
      #|
      #|    local best = nil
      #|    local best_priority = -1
      #|
      #|    for part in value:gmatch('[^;]+') do
      #|        local trimmed = part:match('^%s*(.-)%s*$')
      #|        local priority = Access.classify_access(trimmed, profile)
      #|        if priority > best_priority then
      #|            best = trimmed
      #|            best_priority = priority
      #|        end
      #|    end
      #|
      #|    return best or value
      #|end
      #|
      #|return Access
      #|
    ),
  ),
  (
    "profiles/lib/destination.lua",
    (
      #|local Destination = {}
      #|
      #|function Destination.get_directional_tag(way, is_forward, tag)
      #|  local v
      #|  if is_forward then
      #|    v = way:get_value_by_key(tag .. ':forward') or way:get_value_by_key(tag)
      #|  else
      #|    v = way:get_value_by_key(tag .. ':backward') or way:get_value_by_key(tag)
      #|  end
      #|  if v then
      #|    return v.gsub(v, ';', ', ')
      #|  end
      #|end
      #|
      #|-- Assemble destination as: "A59: Düsseldorf, Köln"
      #|--          destination:ref  ^    ^  destination
      #|
      #|function Destination.get_destination(way, is_forward)
      #|  ref  = Destination.get_directional_tag(way, is_forward, 'destination:ref')
      #|  dest = Destination.get_directional_tag(way, is_forward, 'destination')
      #|  street = Destination.get_directional_tag(way, is_forward, 'destination:street')
      #|  if ref and dest then
      #|    return ref .. ': ' .. dest
      #|  else
      #|    return ref or dest or street or ''
      #|  end
      #|end
      #|
      #|return Destination
      #|
    ),
  ),
  (
    "profiles/lib/guidance.lua",
    (
      #|local Tags = require('lib/tags')
      #|local Set = require('lib/set')
      #|
      #|local Guidance = {}
      #|
      #|-- Guidance: Default Mapping from roads to types/priorities
      #|highway_classes = {
      #|  motorway = road_priority_class.motorway,
      #|  motorway_link = road_priority_class.motorway_link,
      #|  trunk = road_priority_class.trunk,
      #|  trunk_link = road_priority_class.trunk_link,
      #|  primary = road_priority_class.primary,
      #|  primary_link = road_priority_class.primary_link,
      #|  secondary = road_priority_class.secondary,
      #|  secondary_link = road_priority_class.secondary_link,
      #|  tertiary = road_priority_class.tertiary,
      #|  tertiary_link = road_priority_class.tertiary_link,
      #|  unclassified = road_priority_class.unclassified,
      #|  residential = road_priority_class.main_residential,
      #|  service = road_priority_class.alley,
      #|  living_street = road_priority_class.side_residential,
      #|  track = road_priority_class.bike_path,
      #|  path = road_priority_class.bike_path,
      #|  footway = road_priority_class.foot_path,
      #|  pedestrian = road_priority_class.foot_path,
      #|  steps = road_priority_class.foot_path
      #|}
      #|
      #|default_highway_class = road_priority_class.connectivity;
      #|
      #|motorway_types = Set {
      #|  'motorway',
      #|  'motorway_link',
      #|  'trunk',
      #|  'trunk_link'
      #|}
      #|
      #|-- these road types are set with a car in mind. For bicycle/walk we probably need different ones
      #|road_types = Set {
      #|  'motorway',
      #|  'motorway_link',
      #|  'trunk',
      #|  'trunk_link',
      #|  'primary',
      #|  'primary_link',
      #|  'secondary',
      #|  'secondary_link',
      #|  'tertiary',
      #|  'tertiary_link',
      #|  'unclassified',
      #|  'residential',
      #|  'living_street'
      #|}
      #|
      #|link_types = Set {
      #|  'motorway_link',
      #|  'trunk_link',
      #|  'primary_link',
      #|  'secondary_link',
      #|  'tertiary_link'
      #|}
      #|
      #|-- roads like parking lots are very unimportant for normal driving
      #|parking_class = Set{
      #|    'parking_aisle',
      #|    'driveway',
      #|    'drive-through',
      #|    'emergency_access'
      #|}
      #|
      #|local function to_number_uint(s)
      #|  local n = tonumber(s)
      #|  if n ~= nil and n > 0 and n % 1 == 0 then
      #|    -- Convert to integer (math.floor) to ensure Sol2 binding accepts it
      #|    return math.floor(n)
      #|  end
      #|  return nil
      #|end
      #|
      #|function Guidance.set_classification (highway, result, input_way)
      #|  if motorway_types[highway] then
      #|    result.road_classification.motorway_class = true
      #|  end
      #|  if link_types[highway] then
      #|    result.road_classification.link_class = true
      #|  end
      #|
      #|  -- All service roads are recognised as alley
      #|  if highway ~= nil and highway == 'service' then
      #|    local service_type = input_way:get_value_by_key('service');
      #|    if service_type ~= nil and parking_class[service_type] then
      #|      result.road_classification.road_priority_class = road_priority_class.alley
      #|    else
      #|      if service_type ~= nil and service_type == 'alley' then
      #|        result.road_classification.road_priority_class = road_priority_class.alley
      #|      else
      #|        if service_type == nil then
      #|          result.road_classification.road_priority_class = road_priority_class.alley
      #|        else
      #|          result.road_classification.road_priority_class = highway_classes[highway]
      #|        end
      #|      end
      #|    end
      #|  else
      #|    if highway_classes[highway] ~= nil then
      #|      result.road_classification.road_priority_class = highway_classes[highway]
      #|    else
      #|      result.road_classification.road_priority_class = default_highway_class
      #|    end
      #|  end
      #|  if road_types[highway] then
      #|    result.road_classification.may_be_ignored = false;
      #|  else
      #|    result.road_classification.may_be_ignored = true;
      #|  end
      #|
      #|  local lane_count = input_way:get_value_by_key("lanes")
      #|  if lane_count then
      #|    local lc = to_number_uint(lane_count)
      #|    if lc ~= nil then
      #|      result.road_classification.num_lanes = lc
      #|    end
      #|  else
      #|    local total_count = 0
      #|    local forward_count = input_way:get_value_by_key("lanes:forward")
      #|    if forward_count then
      #|      local fc = to_number_uint(forward_count)
      #|      if fc ~= nil then
      #|        total_count = fc
      #|      end
      #|    end
      #|    local backward_count = input_way:get_value_by_key("lanes:backward")
      #|    if backward_count then
      #|      local bc = to_number_uint(backward_count)
      #|      if bc ~= nil then
      #|        total_count = total_count + bc
      #|      end
      #|    end
      #|    if total_count ~= 0 then
      #|      result.road_classification.num_lanes = total_count
      #|    end
      #|  end
      #|end
      #|
      #|-- returns forward,backward psv lane count
      #|local function get_psv_counts(way,data)
      #|  local psv_forward, psv_backward = Tags.get_forward_backward_by_key(way,data,'lanes:psv')
      #|  local taxi_forward, taxi_backward = Tags.get_forward_backward_by_key(way,data,'lanes:taxi')
      #|  local share_taxi_forward, share_taxi_backward = Tags.get_forward_backward_by_key(way,data,'lanes:share_taxi')
      #|  local minibus_forward, minibus_backward = Tags.get_forward_backward_by_key(way,data,'lanes:minibus')
      #|  local bus_forward, bus_backward = Tags.get_forward_backward_by_key(way,data,'lanes:bus')
      #|  psv_forward = psv_forward or taxi_forward or share_taxi_forward or minibus_forward or bus_forward
      #|  psv_backward = psv_backward or taxi_backward or share_taxi_backward or minibus_backward or bus_backward
      #|
      #|  if psv_forward then
      #|    psv_forward = to_number_uint(psv_forward)
      #|  end
      #|  if psv_backward then
      #|    psv_backward = to_number_uint(psv_backward)
      #|  end
      #|  return psv_forward or 0,
      #|         psv_backward or 0
      #|end
      #|
      #|-- trims lane string with regard to supported lanes
      #|local function process_lanes(turn_lanes,vehicle_lanes,first_count,second_count)
      #|  if turn_lanes then
      #|    if vehicle_lanes then
      #|      return applyAccessTokens(turn_lanes,vehicle_lanes)
      #|    elseif first_count ~= 0 or second_count ~= 0 then
      #|      return trimLaneString(turn_lanes, first_count, second_count)
      #|    else
      #|      return turn_lanes
      #|    end
      #|  end
      #|end
      #|
      #|-- this is broken for left-sided driving. It needs to switch left and right in case of left-sided driving
      #|function Guidance.get_turn_lanes(way,data)
      #|  local psv_fw, psv_bw = get_psv_counts(way,data)
      #|  local turn_lanes_fw, turn_lanes_bw = Tags.get_forward_backward_by_key(way,data,'turn:lanes')
      #|  local vehicle_lanes_fw, vehicle_lanes_bw = Tags.get_forward_backward_by_key(way,data,'vehicle:lanes')
      #|
      #|  --note: backward lanes swap psv_bw and psv_fw
      #|  return process_lanes(turn_lanes_fw,vehicle_lanes_fw,psv_bw,psv_fw) or turn_lanes,
      #|         process_lanes(turn_lanes_bw,vehicle_lanes_bw,psv_fw,psv_bw) or turn_lanes
      #|end
      #|
      #|return Guidance
      #|
    ),
  ),
  (
    "profiles/lib/maxspeed.lua",
    (
      #|local math = math
      #|
      #|local MaxSpeed = {}
      #|
      #|function MaxSpeed.limit(way,max,maxf,maxb)
      #|  if maxf and maxf>0 then
      #|    way.forward_speed = math.min(way.forward_speed, maxf)
      #|  elseif max and max>0 then
      #|    way.forward_speed = math.min(way.forward_speed, max)
      #|  end
      #|
      #|  if maxb and maxb>0 then
      #|    way.backward_speed = math.min(way.backward_speed, maxb)
      #|  elseif max and max>0 then
      #|    way.backward_speed = math.min(way.backward_speed, max)
      #|  end
      #|end
      #|
      #|return MaxSpeed
      #|
    ),
  ),
  (
    "profiles/lib/measure.lua",
    (
      #|local Sequence = require('lib/sequence')
      #|
      #|Measure = {}
      #|
      #|-- measurements conversion constants
      #|local inch_to_meters = 0.0254
      #|local feet_to_inches = 12
      #|local pound_to_kilograms = 0.45359237
      #|local miles_to_kilometers = 1.609
      #|
      #|-- Parse speed value as kilometers by hours.
      #|function Measure.parse_value_speed(source)
      #|  local n = tonumber(source:match("%d*"))
      #|  if n then
      #|    if string.match(source, "mph") or string.match(source, "mp/h") then
      #|      n = n * miles_to_kilometers
      #|    end
      #|    return n
      #|  end
      #|end
      #|
      #|--- Parse string as a height in meters.
      #|--- according to http://wiki.openstreetmap.org/wiki/Key:maxheight
      #|function Measure.parse_value_meters(value)
      #|  local n = tonumber(value:gsub(",", "."):match("%d+%.?%d*"))
      #|  if n then
      #|    inches = value:match("'.*")
      #|    if inches then -- Imperial unit to metric
      #|      -- try to parse feets/inch
      #|      n = n * feet_to_inches
      #|      local m = tonumber(inches:match("%d+"))
      #|      if m then
      #|        n = n + m
      #|      end
      #|      n = n * inch_to_meters
      #|    end
      #|    return n
      #|  end
      #|end
      #|
      #|--- Parse weight value in kilograms.
      #|--- according to https://wiki.openstreetmap.org/wiki/Key:maxweight
      #|function Measure.parse_value_kilograms(value)
      #|  local n = tonumber(value:gsub(",", "."):match("%d+%.?%d*"))
      #|  if n then
      #|    if string.match(value, "lbs") then
      #|      n = n * pound_to_kilograms
      #|    elseif string.match(value, "kg") then
      #|      -- n = n
      #|    else -- Default, metric tons
      #|      n = n * 1000
      #|    end
      #|    return n
      #|  end
      #|end
      #|
      #|--- Get maxspeed of specified way in kilometers by hours.
      #|function Measure.get_max_speed(raw_value)
      #|  if raw_value then
      #|    return Measure.parse_value_speed(raw_value)
      #|  end
      #|end
      #|
      #|-- default maxheight value defined in https://wiki.openstreetmap.org/wiki/Key:maxheight#Non-numerical_values
      #|local default_maxheight = 4.5
      #|-- Available Non numerical values equal to 4.5; below_default and no_indications are not considered
      #|local height_non_numerical_values = Set { "default", "none", "no-sign", "unsigned" }
      #|
      #|--- Get maxheight of specified way in meters. If there are no
      #|--- max height, then return nil
      #|function Measure.get_max_height(raw_value, element)
      #|  if raw_value then
      #|    if height_non_numerical_values[raw_value] then
      #|      if element then
      #|        return tonumber(element:get_location_tag('maxheight')) or default_maxheight
      #|      else
      #|        return default_maxheight
      #|      end
      #|    else
      #|      return Measure.parse_value_meters(raw_value)
      #|    end
      #|  end
      #|end
      #|
      #|--- Get maxwidth of specified way in meters.
      #|function Measure.get_max_width(raw_value)
      #|  if raw_value then
      #|    return Measure.parse_value_meters(raw_value)
      #|  end
      #|end
      #|
      #|--- Get maxlength of specified way in meters.
      #|function Measure.get_max_length(raw_value)
      #|  if raw_value then
      #|    return Measure.parse_value_meters(raw_value)
      #|  end
      #|end
      #|
      #|--- Get maxweight/maxweightrating of specified way in kilogramms.
      #|function Measure.get_max_weight(raw_value)
      #|  if raw_value then
      #|    return Measure.parse_value_kilograms(raw_value)
      #|  end
      #|end
      #|
      #|
      #|return Measure;
      #|
    ),
  ),
  (
    "profiles/lib/obstacles.lua",
    (
      #|-- Assigns obstacle value to nodes as defined by
      #|-- include/extractor/obstacles.hpp
      #|
      #|local Obstacles = {}
      #|
      #|-- process the obstacles at the given node
      #|-- note: does not process barriers
      #|function Obstacles.process_node(profile, node)
      #|    local highway = node:get_value_by_key("highway")
      #|    if highway then
      #|        local type = obstacle_type[highway]
      #|        -- barriers already handled in car.lua
      #|        if type and type ~= obstacle_type.barrier then
      #|            local direction = node:get_value_by_key("direction")
      #|            local weight = 0
      #|            local duration = 0
      #|            local minor = false
      #|
      #|            if type == obstacle_type.traffic_signals then
      #|                -- traffic_signals:direction trumps direction
      #|                direction = node:get_value_by_key("traffic_signals:direction") or direction
      #|                -- traffic_signal_penalty is deprecated
      #|                -- but there's still unit_tests using it
      #|                duration = profile.properties.traffic_signal_penalty or 2
      #|            end
      #|            if type == obstacle_type.stop then
      #|                if node:get_value_by_key("stop") == "minor" then
      #|                    type = obstacle_type.stop_minor
      #|                end
      #|                duration = 2
      #|            end
      #|            if type == obstacle_type.give_way then
      #|                duration = 1
      #|            end
      #|            obstacle_map:add(node, Obstacle.new(type, obstacle_direction[direction] or obstacle_direction.none, duration, weight))
      #|        end
      #|    end
      #|end
      #|
      #|-- return true if the source road of this turn is a minor road at the intersection
      #|function Obstacles.entering_by_minor_road(turn)
      #|    -- implementation: comparing road speeds (anybody has a better idea?)
      #|    local max_speed = turn.target_speed
      #|    for _, turn_leg in pairs(turn.roads_on_the_right) do
      #|        max_speed = math.max(max_speed, turn_leg.speed)
      #|    end
      #|    for _, turn_leg in pairs(turn.roads_on_the_left) do
      #|        max_speed = math.max(max_speed, turn_leg.speed)
      #|    end
      #|    return max_speed > turn.source_speed
      #|end
      #|
      #|return Obstacles
      #|
    ),
  ),
  (
    "profiles/lib/pprint.lua",
    (
      #|-- Easy way to print data structes
      #|-- From https://github.com/jagt/pprint.lua, file is license as pubic domain
      #|
      #|local pprint = { VERSION = '0.1' }
      #|
      #|pprint.defaults = {
      #|    -- type display trigger, hide not useful datatypes by default
      #|    -- custom types are treated as table
      #|    show_nil = true,
      #|    show_boolean = true,
      #|    show_number = true,
      #|    show_string = true,
      #|    show_table = true,
      #|    show_function = false,
      #|    show_thread = false,
      #|    show_userdata = false,
      #|    -- additional display trigger
      #|    show_metatable = false,     -- show metatable
      #|    show_all = false,           -- override other show settings and show everything
      #|    use_tostring = false,       -- use __tostring to print table if available
      #|    filter_function = nil,      -- called like callback(value[,key, parent]), return truty value to hide
      #|    object_cache = 'local',     -- cache blob and table to give it a id, 'local' cache per print, 'global' cache
      #|                                -- per process, falsy value to disable (might cause infinite loop)
      #|    -- format settings
      #|    indent_size = 2,            -- indent for each nested table level
      #|    level_width = 80,           -- max width per indent level
      #|    wrap_string = true,         -- wrap string when it's longer than level_width
      #|    wrap_array = false,         -- wrap every array elements
      #|    sort_keys = true,           -- sort table keys
      #|}
      #|
      #|local TYPES = {
      #|    ['nil'] = 1, ['boolean'] = 2, ['number'] = 3, ['string'] = 4, 
      #|    ['table'] = 5, ['function'] = 6, ['thread'] = 7, ['userdata'] = 8
      #|}
      #|
      #|-- seems this is the only way to escape these, as lua don't know how to map char '\a' to 'a'
      #|local ESCAPE_MAP = {
      #|    ['\a'] = '\\a', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r',
      #|    ['\t'] = '\\t', ['\v'] = '\\v', ['\\'] = '\\\\',
      #|}
      #|
      #|-- generic utilities
      #|local function escape(s)
      #|    s = s:gsub('([%c\\])', ESCAPE_MAP)
      #|    local dq = s:find('"') 
      #|    local sq = s:find("'")
      #|    if dq and sq then
      #|        return s:gsub('"', '\\"'), '"'
      #|    elseif sq then
      #|        return s, '"'
      #|    else
      #|        return s, "'"
      #|    end
      #|end
      #|
      #|local function is_plain_key(key)
      #|    return type(key) == 'string' and key:match('^[%a_][%a%d_]*$')
      #|end
      #|
      #|local CACHE_TYPES = {
      #|    ['table'] = true, ['function'] = true, ['thread'] = true, ['userdata'] = true
      #|}
      #|
      #|-- cache would be populated to be like:
      #|-- {
      #|--     function = { `fun1` = 1, _cnt = 1 }, -- object id
      #|--     table = { `table1` = 1, `table2` = 2, _cnt = 2 },
      #|--     visited_tables = { `table1` = 7, `table2` = 8  }, -- visit count
      #|-- }
      #|-- use weakrefs to avoid accidentall adding refcount
      #|local function cache_apperance(obj, cache, option)
      #|    if not cache.visited_tables then
      #|        cache.visited_tables = setmetatable({}, {__mode = 'k'})
      #|    end
      #|    local t = type(obj)
      #|
      #|    -- TODO can't test filter_function here as we don't have the ix and key,
      #|    -- might cause different results?
      #|    -- respect show_xxx and filter_function to be consistent with print results
      #|    if (not TYPES[t] and not option.show_table)
      #|        or (TYPES[t] and not option['show_'..t]) then
      #|        return
      #|    end
      #|
      #|    if CACHE_TYPES[t] or TYPES[t] == nil then
      #|        if not cache[t] then
      #|            cache[t] = setmetatable({}, {__mode = 'k'})
      #|            cache[t]._cnt = 0
      #|        end
      #|        if not cache[t][obj] then
      #|            cache[t]._cnt = cache[t]._cnt + 1
      #|            cache[t][obj] = cache[t]._cnt
      #|        end
      #|    end
      #|    if t == 'table' or TYPES[t] == nil then
      #|        if cache.visited_tables[obj] == false then
      #|            -- already printed, no need to mark this and its children anymore
      #|            return
      #|        elseif cache.visited_tables[obj] == nil then
      #|            cache.visited_tables[obj] = 1
      #|        else
      #|            -- visited already, increment and continue
      #|            cache.visited_tables[obj] = cache.visited_tables[obj] + 1
      #|            return
      #|        end
      #|        for k, v in pairs(obj) do
      #|            cache_apperance(k, cache, option)
      #|            cache_apperance(v, cache, option)
      #|        end
      #|        local mt = getmetatable(obj)
      #|        if mt and option.show_metatable then
      #|            cache_apperance(mt, cache, option)
      #|        end
      #|    end
      #|end
      #|
      #|-- makes 'foo2' < 'foo100000'. string.sub makes substring anyway, no need to use index based method
      #|local function str_natural_cmp(lhs, rhs)
      #|    while #lhs > 0 and #rhs > 0 do
      #|        local lmid, lend = lhs:find('%d+')
      #|        local rmid, rend = rhs:find('%d+')
      #|        if not (lmid and rmid) then return lhs < rhs end
      #|
      #|        local lsub = lhs:sub(1, lmid-1)
      #|        local rsub = rhs:sub(1, rmid-1)
      #|        if lsub ~= rsub then
      #|            return lsub < rsub
      #|        end
      #|        
      #|        local lnum = tonumber(lhs:sub(lmid, lend))
      #|        local rnum = tonumber(rhs:sub(rmid, rend))
      #|        if lnum ~= rnum then
      #|            return lnum < rnum
      #|        end
      #|
      #|        lhs = lhs:sub(lend+1)
      #|        rhs = rhs:sub(rend+1)
      #|    end
      #|    return lhs < rhs
      #|end
      #|
      #|local function cmp(lhs, rhs)
      #|    local tleft = type(lhs)
      #|    local tright = type(rhs)
      #|    if tleft == 'number' and tright == 'number' then return lhs < rhs end
      #|    if tleft == 'string' and tright == 'string' then return str_natural_cmp(lhs, rhs) end
      #|    if tleft == tright then return str_natural_cmp(tostring(lhs), tostring(rhs)) end
      #|
      #|    -- allow custom types
      #|    local oleft = TYPES[tleft] or 9
      #|    local oright = TYPES[tright] or 9
      #|    return oleft < oright
      #|end
      #|
      #|-- setup option with default
      #|local function make_option(option)
      #|    if option == nil then
      #|        option = {}
      #|    end
      #|    for k, v in pairs(pprint.defaults) do
      #|        if option[k] == nil then
      #|            option[k] = v
      #|        end
      #|        if option.show_all then
      #|            for t, _ in pairs(TYPES) do
      #|                option['show_'..t] = true
      #|            end
      #|            option.show_metatable = true
      #|        end
      #|    end
      #|    return option
      #|end
      #|
      #|-- override defaults and take effects for all following calls
      #|function pprint.setup(option)
      #|    pprint.defaults = make_option(option)
      #|end
      #|
      #|-- format lua object into a string
      #|function pprint.pformat(obj, option, printer)
      #|    option = make_option(option)
      #|    local buf = {}
      #|    local function default_printer(s)
      #|        table.insert(buf, s)
      #|    end
      #|    printer = printer or default_printer
      #|
      #|    local cache
      #|    if option.object_cache == 'global' then
      #|        -- steal the cache into a local var so it's not visible from _G or anywhere
      #|        -- still can't avoid user explicitly referentce pprint._cache but it shouldn't happen anyway
      #|        cache = pprint._cache or {}
      #|        pprint._cache = nil
      #|    elseif option.object_cache == 'local' then
      #|        cache = {}
      #|    end
      #|
      #|    local last = '' -- used for look back and remove trailing comma
      #|    local status = {
      #|        indent = '', -- current indent
      #|        len = 0,     -- current line length
      #|    }
      #|
      #|    local wrapped_printer = function(s)
      #|        printer(last)
      #|        last = s
      #|    end
      #|
      #|    local function _indent(d)
      #|        status.indent = string.rep(' ', d + #(status.indent))
      #|    end
      #|
      #|    local function _n(d)
      #|        wrapped_printer('\n')
      #|        wrapped_printer(status.indent)
      #|        if d then
      #|            _indent(d)
      #|        end
      #|        status.len = 0
      #|        return true -- used to close bracket correctly
      #|    end
      #|
      #|    local function _p(s, nowrap)
      #|        status.len = status.len + #s
      #|        if not nowrap and status.len > option.level_width then
      #|            _n()
      #|            wrapped_printer(s)
      #|            status.len = #s
      #|        else
      #|            wrapped_printer(s)
      #|        end
      #|    end
      #|
      #|    local formatter = {}
      #|    local function format(v)
      #|        local f = formatter[type(v)]
      #|        f = f or formatter.table -- allow patched type()
      #|        if option.filter_function and option.filter_function(v, nil, nil) then
      #|            return ''
      #|        else
      #|            return f(v)
      #|        end
      #|    end
      #|
      #|    local function tostring_formatter(v)
      #|        return tostring(v)
      #|    end
      #|
      #|    local function number_formatter(n)
      #|        return n == math.huge and '[[math.huge]]' or tostring(n)
      #|    end
      #|
      #|    local function nop_formatter(v)
      #|        return ''
      #|    end
      #|
      #|    local function make_fixed_formatter(t, has_cache)
      #|        if has_cache then
      #|            return function (v)
      #|                return string.format('[[%s %d]]', t, cache[t][v])
      #|            end
      #|        else
      #|            return function (v)
      #|                return '[['..t..']]'
      #|            end
      #|        end
      #|    end
      #|
      #|    local function string_formatter(s, force_long_quote)
      #|        local s, quote = escape(s)
      #|        local quote_len = force_long_quote and 4 or 2
      #|        if quote_len + #s + status.len > option.level_width then
      #|            _n()
      #|            -- only wrap string when is longer than level_width
      #|            if option.wrap_string and #s + quote_len > option.level_width then
      #|                -- keep the quotes together
      #|                _p('[[')
      #|                while #s + status.len >= option.level_width do
      #|                    local seg = option.level_width - status.len
      #|                    _p(string.sub(s, 1, seg), true)
      #|                    _n()
      #|                    s = string.sub(s, seg+1)
      #|                end
      #|                _p(s) -- print the remaining parts
      #|                return ']]' 
      #|            end
      #|        end
      #|
      #|        return force_long_quote and '[['..s..']]' or quote..s..quote
      #|    end
      #|
      #|    local function table_formatter(t)
      #|        if option.use_tostring then
      #|            local mt = getmetatable(t)
      #|            if mt and mt.__tostring then
      #|                return string_formatter(tostring(t), true)
      #|            end
      #|        end
      #|
      #|        local print_header_ix = nil
      #|        local ttype = type(t)
      #|        if option.object_cache then
      #|            local cache_state = cache.visited_tables[t]
      #|            local tix = cache[ttype][t]
      #|            -- FIXME should really handle `cache_state == nil`
      #|            -- as user might add things through filter_function
      #|            if cache_state == false then
      #|                -- already printed, just print the the number
      #|                return string_formatter(string.format('%s %d', ttype, tix), true)
      #|            elseif cache_state > 1 then
      #|                -- appeared more than once, print table header with number
      #|                print_header_ix = tix
      #|                cache.visited_tables[t] = false
      #|            else
      #|                -- appeared exactly once, print like a normal table
      #|            end
      #|        end
      #|
      #|        local tlen = #t
      #|        local wrapped = false
      #|        _p('{')
      #|        _indent(option.indent_size)
      #|        _p(string.rep(' ', option.indent_size - 1))
      #|        if print_header_ix then
      #|            _p(string.format('--[[%s %d]] ', ttype, print_header_ix))
      #|        end
      #|        for ix = 1,tlen do
      #|            local v = t[ix]
      #|            if formatter[type(v)] == nop_formatter or 
      #|               (option.filter_function and option.filter_function(v, ix, t)) then
      #|               -- pass
      #|            else
      #|                if option.wrap_array then
      #|                    wrapped = _n()
      #|                end
      #|                _p(format(v)..', ')
      #|            end
      #|        end
      #|
      #|        -- hashmap part of the table, in contrast to array part
      #|        local function is_hash_key(k)
      #|            local numkey = tonumber(k)
      #|            if numkey ~= k or numkey > tlen then
      #|                return true
      #|            end
      #|        end
      #|
      #|        local function print_kv(k, v, t)
      #|            -- can't use option.show_x as obj may contain custom type
      #|            if formatter[type(v)] == nop_formatter or
      #|               formatter[type(k)] == nop_formatter or 
      #|               (option.filter_function and option.filter_function(v, k, t)) then
      #|                return
      #|            end
      #|            wrapped = _n()
      #|            if is_plain_key(k) then
      #|                _p(k, true)
      #|            else
      #|                _p('[')
      #|                -- [[]] type string in key is illegal, needs to add spaces inbetween
      #|                local k = format(k)
      #|                if string.match(k, '%[%[') then
      #|                    _p(' '..k..' ', true)
      #|                else
      #|                    _p(k, true)
      #|                end
      #|                _p(']')
      #|            end
      #|            _p(' = ', true)
      #|            _p(format(v), true)
      #|            _p(',', true)
      #|        end
      #|
      #|        if option.sort_keys then
      #|            local keys = {}
      #|            for k, _ in pairs(t) do
      #|                if is_hash_key(k) then
      #|                    table.insert(keys, k)
      #|                end
      #|            end
      #|            table.sort(keys, cmp)
      #|            for _, k in ipairs(keys) do
      #|                print_kv(k, t[k], t)
      #|            end
      #|        else
      #|            for k, v in pairs(t) do
      #|                if is_hash_key(k) then
      #|                    print_kv(k, v, t)
      #|                end
      #|            end
      #|        end
      #|
      #|        if option.show_metatable then
      #|            local mt = getmetatable(t)
      #|            if mt then
      #|                print_kv('__metatable', mt, t)
      #|            end
      #|        end
      #|
      #|        _indent(-option.indent_size)
      #|        -- make { } into {}
      #|        last = string.gsub(last, '^ +$', '')
      #|        -- peek last to remove trailing comma
      #|        last = string.gsub(last, ',%s*$', ' ')
      #|        if wrapped then
      #|            _n()
      #|        end
      #|        _p('}')
      #|
      #|        return ''
      #|    end
      #|
      #|    -- set formatters
      #|    formatter['nil'] = option.show_nil and tostring_formatter or nop_formatter
      #|    formatter['boolean'] = option.show_boolean and tostring_formatter or nop_formatter
      #|    formatter['number'] = option.show_number and number_formatter or nop_formatter -- need to handle math.huge
      #|    formatter['function'] = option.show_function and make_fixed_formatter('function', option.object_cache) or nop_formatter
      #|    formatter['thread'] = option.show_thread and make_fixed_formatter('thread', option.object_cache) or nop_formatter
      #|    formatter['userdata'] = option.show_userdata and make_fixed_formatter('userdata', option.object_cache) or nop_formatter
      #|    formatter['string'] = option.show_string and string_formatter or nop_formatter
      #|    formatter['table'] = option.show_table and table_formatter or nop_formatter
      #|
      #|    if option.object_cache then
      #|        -- needs to visit the table before start printing
      #|        cache_apperance(obj, cache, option)
      #|    end
      #|
      #|    _p(format(obj))
      #|    printer(last) -- close the buffered one
      #|
      #|    -- put cache back if global
      #|    if option.object_cache == 'global' then
      #|        pprint._cache = cache
      #|    end
      #|
      #|    return table.concat(buf)
      #|end
      #|
      #|-- pprint all the arguments
      #|function pprint.pprint( ... )
      #|    local args = {...}
      #|    -- select will get an accurate count of array len, counting trailing nils
      #|    local len = select('#', ...)
      #|    for ix = 1,len do
      #|        pprint.pformat(args[ix], nil, io.write)
      #|        io.write('\n')
      #|    end
      #|end
      #|
      #|setmetatable(pprint, {
      #|    __call = function (_, ...)
      #|        pprint.pprint(...)
      #|    end
      #|})
      #|
      #|return pprint
      #|
    ),
  ),
  (
    "profiles/lib/profile_debugger.lua",
    (
      #|-- Enable calling our lua profile code directly from the lua command line,
      #|-- which makes it easier to debug.
      #|-- We simulate the normal C++ environment by defining the required globals and functions.
      #|
      #|-- See debug_example.lua for an example of how to require and use this file.
      #|
      #|-- for more convenient printing of tables
      #|local pprint = require('lib/pprint')
      #|
      #|
      #|-- globals that are normally set from C++
      #|
      #|-- should match values defined in include/extractor/road_classification.hpp
      #|road_priority_class = {
      #|  motorway = 0,
      #|  trunk = 2,
      #|  primary = 4,
      #|  secondary = 6,
      #|  tertiary = 8,
      #|  main_residential = 10,
      #|  side_residential = 11,
      #|  link_road = 14,
      #|  bike_path = 16,
      #|  foot_path = 18,
      #|  connectivity = 31,
      #|}
      #|
      #|-- should match values defined in include/extractor/travel_mode.hpp
      #|mode = {
      #|  inaccessible = 0,
      #|  driving = 1,
      #|  cycling = 2,
      #|  walking = 3,
      #|  ferry = 4,
      #|  train = 5,
      #|  pushing_bike = 6,
      #|}
      #|
      #|-- Mock C++ helper functions which are called from LUA.
      #|-- TODO
      #|-- Debugging LUA code that uses these will not work correctly
      #|-- unless we reimplement the methods in LUA.
      #|
      #|function durationIsValid(str)
      #|  return true
      #|end
      #|
      #|function parseDuration(str)
      #|  return 1
      #|end
      #|
      #|function canonicalizeStringList(str)
      #|  return str
      #|end
      #|
      #| 
      #| 
      #|-- debug helper
      #|local Debug = {}
      #| 
      #|-- helpers for sorting associative array
      #|function Debug.get_keys_sorted_by_value(tbl, sortFunction)
      #|  local keys = {}
      #|  for key in pairs(tbl) do
      #|    table.insert(keys, key)
      #|  end
      #|
      #|  table.sort(keys, function(a, b)
      #|    return sortFunction(tbl[a], tbl[b])
      #|  end)
      #|
      #|  return keys
      #|end
      #|
      #|-- helper for printing sorted array
      #|function Debug.print_sorted(sorted,associative)
      #|  for _, key in ipairs(sorted) do
      #|    print(associative[key], key)
      #|  end
      #|end
      #|
      #|function Debug.report_tag_fetches()
      #|  print("Tag fetches:")
      #|  sorted_counts = Debug.get_keys_sorted_by_value(Debug.tags.counts, function(a, b) return a > b end)
      #|  Debug.print_sorted(sorted_counts, Debug.tags.counts)
      #|  print(Debug.tags.total, 'total')
      #|end
      #|
      #|function Debug.load_profile(profile)
      #|  Debug.functions = require(profile)
      #|  Debug.profile = Debug.functions.setup()
      #|end
      #|
      #|function Debug.reset_tag_fetch_counts()
      #|  Debug.tags = {
      #|    total = 0,
      #|    counts = {}
      #|  }
      #|end
      #|
      #|function Debug.register_tag_fetch(k)
      #|  if Debug.tags.total then
      #|    Debug.tags.total = Debug.tags.total + 1
      #|  else
      #|    Debug['tags']['total'] = 1
      #|  end
      #|
      #|  if Debug['tags']['counts'][k] then
      #|    Debug['tags']['counts'][k] = Debug['tags']['counts'][k] + 1
      #|  else
      #|    Debug['tags']['counts'][k] = 1
      #|  end
      #|
      #|end
      #|
      #|function Debug.process_way(way,result)
      #|  
      #|  -- setup result table
      #|  result.road_classification = {}
      #|  result.forward_speed = -1
      #|  result.backward_speed = -1
      #|  result.duration = 0
      #|  result.forward_classes = {}
      #|  result.backward_classes = {}
      #|  
      #|  -- intercept tag functions normally provided via C++
      #|  function way:get_value_by_key(k)
      #|    Debug.register_tag_fetch(k)
      #|    return self[k]
      #|  end
      #|  function way:get_location_tag(k)
      #|    return nil
      #|  end
      #|  
      #|  -- reset tag counts
      #|  Debug:reset_tag_fetch_counts()
      #|  
      #|   -- call the way processsing function
      #|  Debug.functions.process_way(Debug.profile,way,result)
      #|end
      #|
      #|return Debug
      #|
    ),
  ),
  (
    "profiles/lib/relations.lua",
    (
      #|-- Profile functions dealing with various aspects of relation parsing
      #|--
      #|-- You can run a selection you find useful in your profile,
      #|-- or do you own processing if/when required.
      #|
      #|Utils = require('lib/utils')
      #|
      #|Relations = {}
      #|
      #|function is_direction(role)
      #|  return (role == 'north' or role == 'south' or role == 'west' or role == 'east')
      #|end
      #|
      #|-- match ref values to relations data
      #|function Relations.match_to_ref(relations, ref)
      #|
      #|  function calculate_scores(refs, tag_value)
      #|    local tag_tokens = Set(Utils.tokenize_common(tag_value))
      #|    local result = {}
      #|    for i, r in ipairs(refs) do
      #|      local ref_tokens = Utils.tokenize_common(r)
      #|      local score = 0
      #|
      #|      for _, t in ipairs(ref_tokens) do
      #|        if tag_tokens[t] then
      #|          if Utils.is_number(t) then
      #|            score = score + 2
      #|          else
      #|            score = score + 1
      #|          end
      #|        end
      #|      end
      #|
      #|      result[r] = score
      #|    end
      #|
      #|    return result
      #|  end
      #|
      #|  local references = Utils.string_list_tokens(ref)
      #|  local result_match = {}
      #|  local order = {}
      #|  for i, r in ipairs(references) do
      #|    result_match[r] = { forward = nil, backward = nil }
      #|    order[i] = r
      #|  end
      #|
      #|  for i, rel in ipairs(relations) do
      #|    local name_scores = nil
      #|    local name_tokens = {}
      #|    local route_name = rel["route_name"]
      #|    if route_name then
      #|      name_scores = calculate_scores(references, route_name)
      #|    end
      #|
      #|    local ref_scores = nil
      #|    local ref_tokens = {}
      #|    local route_ref = rel["route_ref"]
      #|    if route_ref then
      #|      ref_scores = calculate_scores(references, route_ref)
      #|    end
      #|
      #|    -- merge scores
      #|    local direction = rel["route_direction"]
      #|    if direction then
      #|      local best_score = -1
      #|      local best_ref = nil
      #|
      #|      function find_best(scores)
      #|        if scores then
      #|          for k ,v in pairs(scores) do
      #|            if v > best_score then
      #|              best_ref = k
      #|              best_score = v
      #|            end
      #|          end
      #|        end
      #|      end
      #|
      #|      find_best(name_scores)
      #|      find_best(ref_scores)
      #|
      #|      if best_ref then
      #|        local result_direction = result_match[best_ref]
      #|
      #|        local is_forward = rel["route_forward"]
      #|        if is_forward == nil then
      #|          result_direction.forward = direction
      #|          result_direction.backward = direction
      #|        elseif is_forward == true then
      #|          result_direction.forward = direction
      #|        else
      #|          result_direction.backward = direction
      #|        end
      #|
      #|        result_match[best_ref] = result_direction
      #|      end
      #|    end
      #|
      #|  end
      #|
      #|  local result = {}
      #|  for i, r in ipairs(order) do
      #|    result[i] = { ref = r, dir = result_match[r] };
      #|  end
      #|
      #|  return result
      #|end
      #|
      #|function get_direction_from_superrel(rel, relations)
      #|  local result = nil
      #|  local result_id = nil
      #|  local rel_id_list = relations:get_relations(rel)
      #|
      #|  function set_result(direction, current_rel)
      #|    if (result ~= nil) and (direction ~= nil) then
      #|      print('WARNING: relation ' .. rel:id() .. ' is a part of more then one supperrelations ' .. result_id .. ' and ' .. current_rel:id())
      #|      result = nil
      #|    else
      #|      result = direction
      #|      result_id = current_rel:id()
      #|    end
      #|  end
      #|
      #|  for i, rel_id in ipairs(rel_id_list) do
      #|    local parent_rel = relations:relation(rel_id)
      #|    if parent_rel:get_value_by_key('type') == 'route' then
      #|      local role = parent_rel:get_role(rel)
      #|
      #|      if is_direction(role) then
      #|        set_result(role, parent_rel)
      #|      else
      #|        local dir = parent_rel:get_value_by_key('direction')
      #|        if is_direction(dir) then
      #|          set_result(dir, parent_rel)
      #|        end
      #|      end
      #|    end
      #|    -- TODO: support forward/backward
      #|  end
      #|
      #|  return result
      #|end
      #|
      #|function Relations.parse_route_relation(rel, way, relations)
      #|  local t = rel:get_value_by_key("type")
      #|  local role = rel:get_role(way)
      #|  local result = {}
      #|
      #|  function add_extra_data(m)
      #|    local name = rel:get_value_by_key("name")
      #|    if name then
      #|      result['route_name'] = name
      #|    end
      #|
      #|    local ref = rel:get_value_by_key("ref")
      #|    if ref then
      #|      result['route_ref'] = ref
      #|    end
      #|  end
      #|
      #|  if t == 'route' then
      #|    local role_direction = nil
      #|    local route = rel:get_value_by_key("route")
      #|    if route == 'road' then
      #|      -- process case, where directions set as role
      #|      if is_direction(role) then
      #|        role_direction = role
      #|      end
      #|    end
      #|
      #|    local tag_direction = nil
      #|    local direction = rel:get_value_by_key('direction')
      #|    if direction then
      #|      direction = string.lower(direction)
      #|      if is_direction(direction) then
      #|        tag_direction = direction
      #|      end
      #|    end
      #|
      #|    -- determine direction
      #|    local result_direction = role_direction
      #|    if result_direction == nil and tag_direction ~= '' then
      #|      result_direction = tag_direction
      #|    end
      #|
      #|    if role_direction ~= nil and tag_direction ~= nil and role_direction ~= tag_direction then
      #|      result_direction = nil
      #|      print('WARNING: conflict direction in role of way ' .. way:id() .. ' and direction tag in relation ' .. rel:id())
      #|    end
      #|
      #|
      #|    -- process superrelations
      #|    local super_dir = get_direction_from_superrel(rel, relations)
      #|
      #|    -- check if there are data error
      #|    if (result_direction ~= nil) and (super_dir ~= nil) and (result_direction ~= super_dir) then
      #|      print('ERROR: conflicting relation directions found for way ' .. way:id() .. 
      #|            ' relation direction is ' .. result_direction .. ' superrelation direction is ' .. super_dir)
      #|      result_direction = nil
      #|    elseif result_direction == nil then
      #|      result_direction = super_dir
      #|    end
      #|
      #|    result['route_direction'] = result_direction
      #|
      #|    if role == 'forward' then
      #|      result['route_forward'] = true
      #|    elseif role == 'backward' then
      #|      result['route_forward'] = false
      #|    else
      #|      result['route_forward'] = nil
      #|    end
      #|
      #|    add_extra_data(m)
      #|  end
      #|
      #|  return result
      #|end
      #|
      #|function Relations.process_way_refs(way, relations, result)
      #|  local parsed_rel_list = {}
      #|  local rel_id_list = relations:get_relations(way)
      #|  for i, rel_id in ipairs(rel_id_list) do
      #|    local rel = relations:relation(rel_id)
      #|    parsed_rel_list[i] = Relations.parse_route_relation(rel, way, relations)
      #|  end
      #|
      #|  -- now process relations data
      #|  local matched_refs = nil;
      #|  if result.ref then
      #|    local match_res = Relations.match_to_ref(parsed_rel_list, result.ref)
      #|
      #|    function gen_ref(is_forward)
      #|      local ref = ''
      #|      for _, m in pairs(match_res) do
      #|        if ref ~= '' then
      #|          ref = ref .. '; '
      #|        end
      #|
      #|        local dir = m.dir.forward
      #|        if is_forward == false then
      #|          dir = m.dir.backward
      #|        end
      #|
      #|        if dir then
      #|          ref = ref .. m.ref .. ' $' .. dir
      #|        else
      #|          ref = ref .. m.ref
      #|        end
      #|      end
      #|
      #|      return ref
      #|    end
      #|
      #|    result.forward_ref = gen_ref(true)
      #|    result.backward_ref = gen_ref(false)
      #|  end
      #|end
      #|
      #|return Relations
      #|
    ),
  ),
  (
    "profiles/lib/sequence.lua",
    (
      #|-- Sequence of items
      #|-- Ordered, but have to loop through items to check for inclusion.
      #|-- Currently the same as a table.
      #|-- Adds the convenience function append() to append to the sequnce.
      #|
      #|function Sequence(source)
      #|  return source
      #|end
      #|
      #|return Sequence
    ),
  ),
  (
    "profiles/lib/set.lua",
    (
      #|-- Set of items
      #|-- Fast check for inclusion, but unordered.
      #|-- 
      #|-- Instead of having to do:
      #|-- whitelist = { 'apple'=true, 'cherries'=true, 'melons'=true }
      #|-- 
      #|-- you can do:
      #|-- whitelist = Set { 'apple', 'cherries', 'melons' }
      #|--
      #|-- and then use it as:
      #|-- print( whitelist['cherries'] )     => true
      #|
      #|function Set(source)
      #|  set = {}
      #|  if source then
      #|    for i,v in ipairs(source) do
      #|      set[v] = true
      #|    end
      #|  end
      #|  return set
      #|end
      #|
      #|return Set
    ),
  ),
  (
    "profiles/lib/tags.lua",
    (
      #|-- Helpers for searching and parsing tags
      #|
      #|local Tags = {}
      #|
      #|-- return [forward,backward] values for a specific tag.
      #|-- e.g. for maxspeed search forward:
      #|--   maxspeed:forward
      #|--   maxspeed
      #|-- and backward:
      #|--   maxspeed:backward
      #|--   maxspeed
      #|
      #|function Tags.get_forward_backward_by_key(way,data,key)
      #|  local forward = way:get_value_by_key(key .. ':forward')
      #|  local backward = way:get_value_by_key(key .. ':backward')
      #|
      #|  if not forward or not backward then
      #|     local common = way:get_value_by_key(key)
      #|
      #|     if data.is_forward_oneway then
      #|        forward = forward or common
      #|     elseif data.is_reverse_oneway then
      #|        backward = backward or common
      #|     else
      #|        forward = forward or common
      #|        backward = backward or common
      #|     end
      #|  end
      #|
      #|  return forward, backward
      #|end
      #|
      #|-- return [forward,backward] values, searching a
      #|-- prioritized sequence of tags
      #|-- e.g. for the sequence [maxspeed,advisory] search forward:
      #|--   maxspeed:forward
      #|--   maxspeed
      #|--   advisory:forward
      #|--   advisory
      #|-- and for backward:
      #|--   maxspeed:backward
      #|--   maxspeed
      #|--   advisory:backward
      #|--   advisory
      #|
      #|function Tags.get_forward_backward_by_set(way,data,keys)
      #|  local forward, backward
      #|  for i,key in ipairs(keys) do
      #|    if not forward then
      #|      forward = way:get_value_by_key(key .. ':forward')
      #|    end
      #|    if not backward then
      #|      backward = way:get_value_by_key(key .. ':backward')
      #|    end
      #|    if not forward or not backward then
      #|      local common = way:get_value_by_key(key)
      #|      forward = forward or common
      #|      backward = backward or common
      #|    end
      #|    if forward and backward then
      #|      break
      #|    end
      #|  end
      #|
      #|  return forward, backward
      #|end
      #|
      #|-- look through a sequence of keys combined with a prefix
      #|-- e.g. for the sequence [motorcar,motor_vehicle,vehicle] and the prefix 'oneway' search for:
      #|-- oneway:motorcar
      #|-- oneway:motor_vehicle
      #|-- oneway:vehicle
      #|
      #|function Tags.get_value_by_prefixed_sequence(way,seq,prefix)
      #|  local v
      #|  for i,key in ipairs(seq) do
      #|    v = way:get_value_by_key(prefix .. ':' .. key)
      #|    if v then
      #|      return v
      #|    end
      #|  end
      #|end
      #|
      #|-- look through a sequence of keys combined with a postfix
      #|-- e.g. for the sequence [motorcar,motor_vehicle,vehicle] and the postfix 'oneway' search for:
      #|-- motorcar:oneway
      #|-- motor_vehicle:oneway
      #|-- vehicle:oneway
      #|
      #|function Tags.get_value_by_postfixed_sequence(way,seq,postfix)
      #|  local v
      #|  for i,key in ipairs(seq) do
      #|    v = way:get_value_by_key(key .. ':' .. postfix)
      #|    if v then
      #|      return v
      #|    end
      #|  end
      #|end
      #|
      #|-- check if key-value pairs are set in a way and return a
      #|-- corresponding constant if it is. e.g. for this input:
      #|--
      #|-- local speeds = {
      #|--  highway = {
      #|--    residential = 20,
      #|--    primary = 40
      #|--  },
      #|--  amenity = {
      #|--    parking = 10
      #|--  }
      #|-- }
      #|--
      #|-- we would check whether the following key-value combinations
      #|-- are set, and return the corresponding constant:
      #|--
      #|-- highway = residential      => 20
      #|-- highway = primary          => 40
      #|-- amenity = parking          => 10
      #|
      #|function Tags.get_constant_by_key_value(way,lookup)
      #|  for key,set in pairs(lookup) do
      #|    local way_value = way:get_value_by_key(key)
      #|    for value,t in pairs(set) do
      #|      if way_value == value then
      #|        return key,value,t
      #|      end
      #|    end
      #|  end
      #|end
      #|
      #|return Tags
      #|
    ),
  ),
  (
    "profiles/lib/traffic_signal.lua",
    (
      #|-- Assigns traffic light value to node as defined by
      #|-- include/extractor/traffic_lights.hpp
      #|
      #|local TrafficSignal = {}
      #|
      #|function TrafficSignal.get_value(node)
      #|    local tag = node:get_value_by_key("highway")
      #|    if "traffic_signals" == tag then
      #|        local direction = node:get_value_by_key("traffic_signals:direction")
      #|        if direction then
      #|            if "forward" == direction then
      #|                return traffic_lights.direction_forward
      #|            end
      #|            if "backward" == direction then
      #|                return traffic_lights.direction_reverse
      #|            end
      #|        end
      #|        -- return traffic_lights.direction_all
      #|        return true
      #|    end
      #|    -- return traffic_lights.none
      #|    return false
      #|end
      #|
      #|return TrafficSignal
      #|
      #|
    ),
  ),
  (
    "profiles/lib/utils.lua",
    (
      #|-- Profile functions to implement common algorithms of data processing
      #|--
      #|-- You can run a selection you find useful in your profile,
      #|-- or do you own processing if/when required.
      #|
      #|Utils = {}
      #|
      #|-- split string 'a; b; c' to table with values ['a', 'b', 'c']
      #|-- so it use just one separator ';'
      #|function Utils.string_list_tokens(str)
      #|  result = {}
      #|  local idx = 0
      #|  for s in str.gmatch(str, "([^;]*)") do
      #|    if s ~= nil and s ~= '' then
      #|      idx = idx + 1
      #|      result[idx] = s:gsub("^%s*(.-)%s*$", "%1")
      #|    end
      #|  end
      #|
      #|  return result
      #|end
      #|
      #|-- same as Utils.StringListTokens, but with many possible separators:
      #|-- ',' | ';' | ' '| '(' | ')'
      #|function Utils.tokenize_common(str)
      #|  result = {}
      #|  local idx = 0
      #|  for s in str.gmatch(str, "%S+") do
      #|    if s ~= nil and s ~= '' then
      #|      idx = idx + 1
      #|      result[idx] = s:gsub("^%s*(.-)%s*$", "%1")
      #|    end
      #|  end
      #|
      #|  return result
      #|end
      #|
      #|-- returns true, if string contains a number
      #|function Utils.is_number(str)
      #|  return (tonumber(str) ~= nil)
      #|end
      #|
      #|return Utils
    ),
  ),
  (
    "profiles/lib/way_handlers.lua",
    (
      #|-- Profile handlers dealing with various aspects of tag parsing
      #|--
      #|-- You can run a selection you find useful in your profile,
      #|-- or do you own processing if/when required.
      #|
      #|
      #|local get_turn_lanes = require("lib/guidance").get_turn_lanes
      #|local set_classification = require("lib/guidance").set_classification
      #|local get_destination = require("lib/destination").get_destination
      #|local Tags = require('lib/tags')
      #|local Measure = require("lib/measure")
      #|local resolve_access = require("lib/access").resolve_access
      #|
      #|WayHandlers = {}
      #|
      #|-- check that way has at least one tag that could imply routability-
      #|-- we store the checked tags in data, to avoid fetching again later
      #|function WayHandlers.tag_prefetch(profile,way,result,data)
      #|  for key,v in pairs(profile.prefetch) do
      #|    data[key] = way:get_value_by_key( key )
      #|  end
      #|
      #|  return next(data) ~= nil
      #|end
      #|
      #|-- set default mode
      #|function WayHandlers.default_mode(profile,way,result,data)
      #|  result.forward_mode = profile.default_mode
      #|  result.backward_mode = profile.default_mode
      #|end
      #|
      #|-- handles name, including ref and pronunciation
      #|function WayHandlers.names(profile,way,result,data)
      #|  -- parse the remaining tags
      #|  local name = way:get_value_by_key("name")
      #|  local pronunciation = way:get_value_by_key("name:pronunciation")
      #|  local ref = way:get_value_by_key("ref")
      #|  local exits = way:get_value_by_key("junction:ref")
      #|
      #|  -- Set the name that will be used for instructions
      #|  if name then
      #|    result.name = name
      #|  else
      #|    -- Fallback for unnamed sidewalks and sidepaths
      #|    -- Use is_sidepath:of:name or street:name when way is marked as a sidepath
      #|    local sidepath_name = way:get_value_by_key("is_sidepath:of:name") or
      #|                          way:get_value_by_key("street:name")
      #|    if sidepath_name then
      #|      local highway = way:get_value_by_key("highway")
      #|      local footway = way:get_value_by_key("footway")
      #|      local cycleway = way:get_value_by_key("cycleway")
      #|      local is_sidepath = way:get_value_by_key("is_sidepath")
      #|      -- Only apply to footway/cycleway/path highway types
      #|      if highway == "footway" or highway == "cycleway" or highway == "path" then
      #|        if footway == "sidewalk" or cycleway == "sidepath" or is_sidepath == "yes" then
      #|          result.name = sidepath_name
      #|        end
      #|      end
      #|    end
      #|  end
      #|
      #|  if ref then
      #|    result.ref = canonicalizeStringList(ref, ";")
      #|  end
      #|
      #|  if pronunciation then
      #|    result.pronunciation = pronunciation
      #|  end
      #|
      #|  if exits then
      #|    result.exits = canonicalizeStringList(exits, ";")
      #|  end
      #|end
      #|
      #|-- junctions
      #|function WayHandlers.roundabouts(profile,way,result,data)
      #|  local junction = way:get_value_by_key("junction");
      #|
      #|  if junction == "roundabout" then
      #|    result.roundabout = true
      #|  end
      #|
      #|  -- See Issue 3361: roundabout-shaped not following roundabout rules.
      #|  -- This will get us "At Strausberger Platz do Maneuver X" instead of multiple quick turns.
      #|  -- In a new API version we can think of having a separate type passing it through to the user.
      #|  if junction == "circular" then
      #|    result.circular = true
      #|  end
      #|end
      #|
      #|-- determine if this way can be used as a start/end point for routing
      #|function WayHandlers.startpoint(profile,way,result,data)
      #|  -- if profile specifies set of allowed start modes, then check for that
      #|  -- otherwise require default mode
      #|  if profile.allowed_start_modes then
      #|    result.is_startpoint = profile.allowed_start_modes[result.forward_mode] == true or
      #|                           profile.allowed_start_modes[result.backward_mode] == true
      #|  else
      #|    result.is_startpoint = result.forward_mode == profile.default_mode or
      #|                           result.backward_mode == profile.default_mode
      #|  end
      #|  -- highway=service and access tags check
      #|  local is_service = data.highway == "service"
      #|  if is_service then
      #|    if profile.service_access_tag_blacklist[data.forward_access] then
      #|      result.is_startpoint = false
      #|    end
      #|  end
      #|end
      #|
      #|-- handle turn lanes
      #|function WayHandlers.turn_lanes(profile,way,result,data)
      #|  local forward, backward = get_turn_lanes(way,data)
      #|
      #|  if forward then
      #|    result.turn_lanes_forward = forward
      #|  end
      #|
      #|  if backward then
      #|    result.turn_lanes_backward = backward
      #|  end
      #|end
      #|
      #|-- set the road classification based on guidance globals configuration
      #|function WayHandlers.classification(profile,way,result,data)
      #|  set_classification(data.highway,result,way)
      #|end
      #|
      #|-- handle destination tags
      #|function WayHandlers.destinations(profile,way,result,data)
      #|  if data.is_forward_oneway or data.is_reverse_oneway then
      #|    local destination = get_destination(way, data.is_forward_oneway)
      #|    result.destinations = canonicalizeStringList(destination, ",")
      #|  end
      #|end
      #|
      #|-- handling ferries and piers
      #|function WayHandlers.ferries(profile,way,result,data)
      #|  local route = data.route
      #|  if route then
      #|    local route_speed = profile.route_speeds[route]
      #|    if route_speed and route_speed > 0 then
      #|     local duration  = way:get_value_by_key("duration")
      #|     if duration and durationIsValid(duration) then
      #|       result.duration = math.max( parseDuration(duration), 1 )
      #|     end
      #|     result.forward_mode = mode.ferry
      #|     result.backward_mode = mode.ferry
      #|     result.forward_speed = route_speed
      #|     result.backward_speed = route_speed
      #|    end
      #|  end
      #|end
      #|
      #|-- handling movable bridges
      #|function WayHandlers.movables(profile,way,result,data)
      #|  local bridge = data.bridge
      #|  if bridge then
      #|    local bridge_speed = profile.bridge_speeds[bridge]
      #|    if bridge_speed and bridge_speed > 0 then
      #|      local capacity_car = way:get_value_by_key("capacity:car")
      #|      if capacity_car ~= 0 then
      #|        result.forward_mode = profile.default_mode
      #|        result.backward_mode = profile.default_mode
      #|        local duration  = way:get_value_by_key("duration")
      #|        if duration and durationIsValid(duration) then
      #|          result.duration = math.max( parseDuration(duration), 1 )
      #|        else
      #|          result.forward_speed = bridge_speed
      #|          result.backward_speed = bridge_speed
      #|        end
      #|      end
      #|    end
      #|  end
      #|end
      #|
      #|-- service roads
      #|function WayHandlers.service(profile,way,result,data)
      #|  local service = way:get_value_by_key("service")
      #|  if service then
      #|    -- Set don't allow access to certain service roads
      #|    if profile.service_tag_forbidden[service] then
      #|      result.forward_mode = mode.inaccessible
      #|      result.backward_mode = mode.inaccessible
      #|      return false
      #|    end
      #|  end
      #|end
      #|
      #|-- all lanes restricted to hov vehicles?
      #|function WayHandlers.has_all_designated_hov_lanes(lanes)
      #|  if not lanes then
      #|    return false
      #|  end
      #|  -- This gmatch call effectively splits the string on | chars.
      #|  -- we append an extra | to the end so that we can match the final part
      #|  for lane in (lanes .. '|'):gmatch("([^|]*)|") do
      #|    if lane and lane ~= "designated" then
      #|      return false
      #|    end
      #|  end
      #|  return true
      #|end
      #|
      #|-- handle high occupancy vehicle tags
      #|function WayHandlers.hov(profile,way,result,data)
      #|  -- respect user-preference for HOV
      #|  if not profile.avoid.hov_lanes then
      #|    return
      #|  end
      #|
      #|  local hov = way:get_value_by_key("hov")
      #|    if "designated" == hov then
      #|      result.forward_restricted = true
      #|      result.backward_restricted = true
      #|  end
      #|
      #|  data.hov_lanes_forward, data.hov_lanes_backward = Tags.get_forward_backward_by_key(way,data,'hov:lanes')
      #|  local all_hov_forward = WayHandlers.has_all_designated_hov_lanes(data.hov_lanes_forward)
      #|  local all_hov_backward = WayHandlers.has_all_designated_hov_lanes(data.hov_lanes_backward)
      #|
      #|  -- in this case we will use turn penalties instead of filtering out
      #|  if profile.properties.weight_name == 'routability' then
      #|    if (all_hov_forward) then
      #|      result.forward_restricted = true
      #|    end
      #|    if (all_hov_backward) then
      #|      result.backward_restricted = true
      #|    end
      #|    return
      #|  end
      #|
      #|  -- filter out ways where all lanes are hov only
      #|  if all_hov_forward then
      #|    result.forward_mode = mode.inaccessible
      #|  end
      #|  if all_hov_backward then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|end
      #|
      #|
      #|-- set highway and access classification by user preference
      #|function WayHandlers.way_classification_for_turn(profile,way,result,data)
      #|  local highway = way:get_value_by_key("highway")
      #|  local access = way:get_value_by_key("access")
      #|
      #|  if highway and profile.highway_turn_classification[highway] then
      #|    assert(profile.highway_turn_classification[highway] < 16, "highway_turn_classification must be smaller than 16")
      #|    result.highway_turn_classification = profile.highway_turn_classification[highway]
      #|  end
      #|  if access and profile.access_turn_classification[access] then
      #|    assert(profile.access_turn_classification[access] < 16, "access_turn_classification must be smaller than 16")
      #|    result.access_turn_classification = profile.access_turn_classification[access]
      #|  end
      #|end
      #|
      #|
      #|-- check accessibility by traversing our access tag hierarchy
      #|function WayHandlers.access(profile,way,result,data)
      #|  data.forward_access, data.backward_access =
      #|    Tags.get_forward_backward_by_set(way,data,profile.access_tags_hierarchy)
      #|
      #|  data.forward_access = resolve_access(data.forward_access, profile)
      #|  data.backward_access = resolve_access(data.backward_access, profile)
      #|
      #|  -- only allow a subset of roads to be treated as restricted
      #|  if profile.restricted_highway_whitelist[data.highway] then
      #|      if profile.restricted_access_tag_list[data.forward_access] then
      #|          result.forward_restricted = true
      #|      end
      #|
      #|      if profile.restricted_access_tag_list[data.backward_access] then
      #|          result.backward_restricted = true
      #|      end
      #|  end
      #|
      #|  -- blacklist access tags that aren't marked as restricted
      #|  if profile.access_tag_blacklist[data.forward_access] and not result.forward_restricted then
      #|    result.forward_mode = mode.inaccessible
      #|  end
      #|
      #|  if profile.access_tag_blacklist[data.backward_access] and not result.backward_restricted then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|
      #|  if result.forward_mode == mode.inaccessible and result.backward_mode == mode.inaccessible then
      #|    return false
      #|  end
      #|end
      #|
      #|-- handle speed (excluding maxspeed)
      #|function WayHandlers.speed(profile,way,result,data)
      #|  if result.forward_speed ~= -1 then
      #|    return        -- abort if already set, eg. by a route
      #|  end
      #|
      #|  local key,value,speed = Tags.get_constant_by_key_value(way,profile.speeds)
      #|
      #|  if speed then
      #|    -- set speed by way type
      #|    result.forward_speed = speed
      #|    result.backward_speed = speed
      #|  else
      #|    -- Set the avg speed on ways that are marked accessible
      #|    if profile.access_tag_whitelist[data.forward_access] then
      #|      result.forward_speed = profile.default_speed
      #|    elseif data.forward_access and not profile.access_tag_blacklist[data.forward_access] then
      #|      result.forward_speed = profile.default_speed -- fallback to the avg speed if access tag is not blacklisted
      #|    elseif not data.forward_access and data.backward_access then
      #|       result.forward_mode = mode.inaccessible
      #|    end
      #|
      #|    if profile.access_tag_whitelist[data.backward_access] then
      #|      result.backward_speed = profile.default_speed
      #|    elseif data.backward_access and not profile.access_tag_blacklist[data.backward_access] then
      #|      result.backward_speed = profile.default_speed -- fallback to the avg speed if access tag is not blacklisted
      #|    elseif not data.backward_access and data.forward_access then
      #|       result.backward_mode = mode.inaccessible
      #|    end
      #|  end
      #|
      #|  if result.forward_speed == -1 and result.backward_speed == -1 and result.duration <= 0 then
      #|    return false
      #|  end
      #|end
      #|
      #|-- add class information
      #|function WayHandlers.classes(profile,way,result,data)
      #|    if not profile.classes then
      #|        return
      #|    end
      #|
      #|    local allowed_classes = Set {}
      #|    for k, v in pairs(profile.classes) do
      #|        allowed_classes[v] = true
      #|    end
      #|
      #|    local forward_toll, backward_toll = Tags.get_forward_backward_by_key(way, data, "toll")
      #|    local forward_route, backward_route = Tags.get_forward_backward_by_key(way, data, "route")
      #|    local tunnel = way:get_value_by_key("tunnel")
      #|
      #|    if allowed_classes["tunnel"] and tunnel and tunnel ~= "no" then
      #|      result.forward_classes["tunnel"] = true
      #|      result.backward_classes["tunnel"] = true
      #|    end
      #|
      #|    if allowed_classes["toll"] and forward_toll == "yes" then
      #|        result.forward_classes["toll"] = true
      #|    end
      #|    if allowed_classes["toll"] and backward_toll == "yes" then
      #|        result.backward_classes["toll"] = true
      #|    end
      #|
      #|    if allowed_classes["ferry"] and forward_route == "ferry" then
      #|        result.forward_classes["ferry"] = true
      #|    end
      #|    if allowed_classes["ferry"] and backward_route == "ferry" then
      #|        result.backward_classes["ferry"] = true
      #|    end
      #|
      #|    if allowed_classes["restricted"] and result.forward_restricted then
      #|        result.forward_classes["restricted"] = true
      #|    end
      #|    if allowed_classes["restricted"] and result.backward_restricted then
      #|        result.backward_classes["restricted"] = true
      #|    end
      #|
      #|    if allowed_classes["motorway"] and (data.highway == "motorway" or data.highway == "motorway_link") then
      #|        result.forward_classes["motorway"] = true
      #|        result.backward_classes["motorway"] = true
      #|    end
      #|end
      #|
      #|-- reduce speed on bad surfaces
      #|function WayHandlers.surface(profile,way,result,data)
      #|  local surface = way:get_value_by_key("surface")
      #|  local tracktype = way:get_value_by_key("tracktype")
      #|  local smoothness = way:get_value_by_key("smoothness")
      #|
      #|  if surface and profile.surface_speeds[surface] then
      #|    result.forward_speed = math.min(profile.surface_speeds[surface], result.forward_speed)
      #|    result.backward_speed = math.min(profile.surface_speeds[surface], result.backward_speed)
      #|  end
      #|  if tracktype and profile.tracktype_speeds[tracktype] then
      #|    result.forward_speed = math.min(profile.tracktype_speeds[tracktype], result.forward_speed)
      #|    result.backward_speed = math.min(profile.tracktype_speeds[tracktype], result.backward_speed)
      #|  end
      #|  if smoothness and profile.smoothness_speeds[smoothness] then
      #|    result.forward_speed = math.min(profile.smoothness_speeds[smoothness], result.forward_speed)
      #|    result.backward_speed = math.min(profile.smoothness_speeds[smoothness], result.backward_speed)
      #|  end
      #|end
      #|
      #|-- scale speeds to get better average driving times
      #|function WayHandlers.penalties(profile,way,result,data)
      #|  -- heavily penalize a way tagged with all HOV lanes
      #|  -- in order to only route over them if there is no other option
      #|  local service_penalty = 1.0
      #|  local service = way:get_value_by_key("service")
      #|  if service and profile.service_penalties[service] then
      #|    service_penalty = profile.service_penalties[service]
      #|  end
      #|
      #|  local width_penalty = 1.0
      #|  local width = Measure.get_max_width(way:get_value_by_key("width"))
      #|  local lanes = math.huge
      #|
      #|  local lanes_string = way:get_value_by_key("lanes")
      #|  if lanes_string and tonumber(lanes_string:match("%d*")) then
      #|    lanes = tonumber(lanes_string:match("%d*"))
      #|  end
      #|
      #|  local is_bidirectional = result.forward_mode ~= mode.inaccessible and
      #|                           result.backward_mode ~= mode.inaccessible
      #|
      #|  -- Apply penalty for roads with no lane markings (on bidirectional roads)
      #|  local lane_markings = way:get_value_by_key("lane_markings")
      #|  if lane_markings == "no" and is_bidirectional then
      #|    width_penalty = profile.lane_markings_penalty
      #|  end
      #|
      #|  if width and is_bidirectional then
      #|    if width <= 3 then
      #|      width_penalty = 0.5
      #|    elseif width < 4 then
      #|      width_penalty = 0.6
      #|    elseif width < 5 then
      #|      width_penalty = 0.75
      #|    elseif width < 6 then
      #|      width_penalty = 0.8
      #|    end
      #|  end
      #|
      #|  if lanes <= 1 and is_bidirectional then
      #|    width_penalty = 0.5
      #|  end
      #|
      #|  -- Handle high frequency reversible oneways (think traffic signal controlled, changing direction every 15 minutes).
      #|  -- Scaling speed to take average waiting time into account plus some more for start / stop.
      #|  local alternating_penalty = 1.0
      #|  if data.oneway == "alternating" then
      #|    alternating_penalty = 0.4
      #|  end
      #|
      #|  local sideroad_penalty = 1.0
      #|  data.sideroad = way:get_value_by_key("side_road")
      #|  if "yes" == data.sideroad or "rotary" == data.sideroad then
      #|    sideroad_penalty = profile.side_road_multiplier
      #|  end
      #|
      #|  local priority_forward_penalty = 1.0
      #|  local priority_backward_penalty = 1.0
      #|  if profile.priority_penalty then
      #|    -- priority_penalty scales the disadvantaged direction's per-direction rate (speed).
      #|    -- A value < 1 reduces that direction's rate, which increases its routing weight
      #|    -- because weight is computed as duration / rate.
      #|    local priority = way:get_value_by_key("priority")
      #|    if priority == "forward" then
      #|      priority_backward_penalty = profile.priority_penalty
      #|    elseif priority == "backward" then
      #|      priority_forward_penalty = profile.priority_penalty
      #|    end
      #|  end
      #|
      #|  local forward_penalty = math.min(service_penalty, width_penalty, alternating_penalty, sideroad_penalty, priority_forward_penalty)
      #|  local backward_penalty = math.min(service_penalty, width_penalty, alternating_penalty, sideroad_penalty, priority_backward_penalty)
      #|
      #|  if profile.properties.weight_name == 'routability' then
      #|    if result.forward_speed > 0 then
      #|      result.forward_rate = (result.forward_speed * forward_penalty) / 3.6
      #|    end
      #|    if result.backward_speed > 0 then
      #|      result.backward_rate = (result.backward_speed * backward_penalty) / 3.6
      #|    end
      #|    if result.duration > 0 then
      #|      -- Only set a bidirectional weight when penalties are equal.
      #|      -- When forward/backward penalties differ (directional penalty), avoid setting result.weight,
      #|      -- so the extractor uses per-direction rates (forward_rate/backward_rate) to compute weights.
      #|      if forward_penalty == backward_penalty then
      #|        result.weight = result.duration / forward_penalty
      #|      end
      #|    end
      #|  end
      #|end
      #|
      #|-- maxspeed and advisory maxspeed
      #|function WayHandlers.maxspeed(profile,way,result,data)
      #|  local keys = Sequence {  'maxspeed:advisory', 'maxspeed', 'source:maxspeed', 'maxspeed:type' }
      #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
      #|  forward = WayHandlers.parse_maxspeed(forward,profile)
      #|  backward = WayHandlers.parse_maxspeed(backward,profile)
      #|
      #|  if forward and forward > 0 then
      #|    result.forward_speed = forward * profile.speed_reduction
      #|  end
      #|
      #|  if backward and backward > 0 then
      #|    result.backward_speed = backward * profile.speed_reduction
      #|  end
      #|end
      #|
      #|function WayHandlers.parse_maxspeed(source,profile)
      #|  if not source then
      #|    return 0
      #|  end
      #|
      #|  local n = Measure.get_max_speed(source)
      #|  if not n then
      #|    -- parse maxspeed like FR:urban
      #|    source = string.lower(source)
      #|    n = profile.maxspeed_table[source]
      #|    if not n then
      #|      local highway_type = string.match(source, "%a%a:(%a+)")
      #|      n = profile.maxspeed_table_default[highway_type]
      #|      if not n then
      #|        n = 0
      #|      end
      #|    end
      #|  end
      #|  return n
      #|end
      #|
      #|-- handle maxheight tags
      #|function WayHandlers.handle_height(profile,way,result,data)
      #|  local keys = Sequence { 'maxheight:physical', 'maxheight' }
      #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
      #|  forward = Measure.get_max_height(forward,way)
      #|  backward = Measure.get_max_height(backward,way)
      #|
      #|  if forward and forward < profile.vehicle_height then
      #|    result.forward_mode = mode.inaccessible
      #|  end
      #|
      #|  if backward and backward < profile.vehicle_height then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|end
      #|
      #|-- handle maxwidth tags
      #|function WayHandlers.handle_width(profile,way,result,data)
      #|  local keys = Sequence { 'maxwidth:physical', 'maxwidth', 'width', 'est_width' }
      #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
      #|  local narrow = way:get_value_by_key('narrow')
      #|
      #|  if ((forward and forward == 'narrow') or (narrow and narrow == 'yes')) and profile.vehicle_width > 2.2 then
      #|    result.forward_mode = mode.inaccessible
      #|  elseif forward then
      #|    forward = Measure.get_max_width(forward)
      #|    if forward and forward <= profile.vehicle_width then
      #|      result.forward_mode = mode.inaccessible
      #|    end
      #|  end
      #|
      #|  if ((backward and backward == 'narrow') or (narrow and narrow == 'yes')) and profile.vehicle_width > 2.2 then
      #|    result.backward_mode = mode.inaccessible
      #|  elseif backward then
      #|    backward = Measure.get_max_width(backward)
      #|    if backward and backward <= profile.vehicle_width then
      #|      result.backward_mode = mode.inaccessible
      #|    end
      #|  end
      #|end
      #|
      #|-- handle maxweight tags
      #|function WayHandlers.handle_weight(profile,way,result,data)
      #|  local keys = Sequence { 'maxweightrating', 'maxweight' }
      #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
      #|  forward = Measure.get_max_weight(forward)
      #|  backward = Measure.get_max_weight(backward)
      #|
      #|  if forward and forward < profile.vehicle_weight then
      #|    result.forward_mode = mode.inaccessible
      #|  end
      #|
      #|  if backward and backward < profile.vehicle_weight then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|end
      #|
      #|-- handle maxlength tags
      #|function WayHandlers.handle_length(profile,way,result,data)
      #|  local keys = Sequence { 'maxlength' }
      #|  local forward, backward = Tags.get_forward_backward_by_set(way,data,keys)
      #|  forward = Measure.get_max_length(forward)
      #|  backward = Measure.get_max_length(backward)
      #|
      #|  if forward and forward < profile.vehicle_length then
      #|    result.forward_mode = mode.inaccessible
      #|  end
      #|
      #|  if backward and backward < profile.vehicle_length then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|end
      #|
      #|-- handle oneways tags
      #|function WayHandlers.oneway(profile,way,result,data)
      #|  if not profile.oneway_handling then
      #|    return
      #|  end
      #|
      #|  local oneway
      #|  if profile.oneway_handling == true then
      #|    oneway = Tags.get_value_by_prefixed_sequence(way,profile.restrictions,'oneway') or way:get_value_by_key("oneway")
      #|  elseif profile.oneway_handling == 'specific' then
      #|    oneway = Tags.get_value_by_prefixed_sequence(way,profile.restrictions,'oneway')
      #|  elseif profile.oneway_handling == 'conditional' then
      #|    -- Following code assumes that `oneway` and `oneway:conditional` tags have opposite values and takes weakest (always `no`).
      #|    -- So if we will have:
      #|    -- oneway=yes, oneway:conditional=no @ (condition1)
      #|    -- oneway=no, oneway:conditional=yes @ (condition2)
      #|    -- condition1 will be always true and condition2 will be always false.
      #|    if way:get_value_by_key("oneway:conditional") then
      #|        oneway = "no"
      #|    else
      #|        oneway = Tags.get_value_by_prefixed_sequence(way,profile.restrictions,'oneway') or way:get_value_by_key("oneway")
      #|    end
      #|  end
      #|
      #|  data.oneway = oneway
      #|
      #|  if oneway == "-1" then
      #|    data.is_reverse_oneway = true
      #|    result.forward_mode = mode.inaccessible
      #|  elseif oneway == "yes" or
      #|         oneway == "1" or
      #|         oneway == "true" then
      #|    data.is_forward_oneway = true
      #|    result.backward_mode = mode.inaccessible
      #|  elseif profile.oneway_handling == true then
      #|    local junction = way:get_value_by_key("junction")
      #|    if data.highway == "motorway" or
      #|       junction == "roundabout" or
      #|       junction == "circular" then
      #|      if oneway ~= "no" then
      #|        -- implied oneway
      #|        data.is_forward_oneway = true
      #|        result.backward_mode = mode.inaccessible
      #|      end
      #|    end
      #|  end
      #|end
      #|
      #|function WayHandlers.weights(profile,way,result,data)
      #|  if profile.properties.weight_name == 'distance' then
      #|    result.weight = -1
      #|     -- set weight rates to 1 for the distance weight, edge weights are distance / rate
      #|    if (result.forward_mode ~= mode.inaccessible and result.forward_speed > 0) then
      #|       result.forward_rate = 1
      #|    end
      #|    if (result.backward_mode ~= mode.inaccessible and result.backward_speed > 0) then
      #|       result.backward_rate = 1
      #|    end
      #|  end
      #|end
      #|
      #|
      #|-- handle general avoid rules
      #|
      #|function WayHandlers.avoid_ways(profile,way,result,data)
      #|  if profile.avoid[data.highway] then
      #|    return false
      #|  end
      #|end
      #|
      #|-- handle various that can block access
      #|function WayHandlers.blocked_ways(profile,way,result,data)
      #|
      #|  -- areas
      #|  if profile.avoid.area and way:get_value_by_key("area") == "yes" then
      #|    return false
      #|  end
      #|
      #|  -- toll roads
      #|  if profile.avoid.toll and way:get_value_by_key("toll") == "yes" then
      #|    return false
      #|  end
      #|
      #|  -- don't route over steps
      #|  if profile.avoid.steps and data.highway == "steps" then
      #|    return false
      #|  end
      #|
      #|  -- construction
      #|  -- TODO if highway is valid then we shouldn't check railway, and vica versa
      #|  if profile.avoid.construction and (data.highway == 'construction' or way:get_value_by_key('railway') == 'construction') then
      #|    return false
      #|  end
      #|
      #|  -- motorroad
      #|  if profile.avoid.motorroad and way:get_value_by_key("motorroad") == "yes" then
      #|    return false
      #|  end
      #|
      #|  -- In addition to the highway=construction tag above handle the construction=* tag
      #|  -- http://wiki.openstreetmap.org/wiki/Key:construction
      #|  -- https://taginfo.openstreetmap.org/keys/construction#values
      #|  if profile.avoid.construction then
      #|    local construction = way:get_value_by_key('construction')
      #|
      #|    -- Of course there are negative tags to handle, too
      #|    if construction and not profile.construction_whitelist[construction] then
      #|      return false
      #|    end
      #|  end
      #|
      #|  -- Not only are there multiple construction tags there is also a proposed=* tag.
      #|  -- http://wiki.openstreetmap.org/wiki/Key:proposed
      #|  -- https://taginfo.openstreetmap.org/keys/proposed#values
      #|  if profile.avoid.proposed and way:get_value_by_key('proposed') then
      #|    -- Only block if the highway itself is 'proposed' (road not yet built).
      #|    -- A road with a real highway type and a proposed upgrade tag (e.g. highway=tertiary,
      #|    -- proposed=secondary) is a real, routable road -- the proposed tag is implicitly ignored.
      #|    if not data.highway or data.highway == 'proposed' then
      #|      return false
      #|    end
      #|  end
      #|
      #|  -- Reversible oneways change direction with low frequency (think twice a day):
      #|  -- do not route over these at all at the moment because of time dependence.
      #|  -- Note: alternating (high frequency) oneways are handled below with penalty.
      #|  if profile.avoid.reversible and way:get_value_by_key("oneway") == "reversible" then
      #|    return false
      #|  end
      #|
      #|  -- impassables
      #|  if profile.avoid.impassable  then
      #|    if way:get_value_by_key("impassable") == "yes" then
      #|      return false
      #|    end
      #|
      #|    if way:get_value_by_key("status") == "impassable" then
      #|      return false
      #|    end
      #|  end
      #|end
      #|
      #|-- Apply vehicle-specific maximum speed cap
      #|-- This handler ensures that no derived speed exceeds the vehicle_max_speed
      #|-- if it is defined in the profile. When vehicle_max_speed is nil, no capping occurs.
      #|function WayHandlers.vehicle_speed_cap(profile,way,result,data)
      #|  if profile.vehicle_max_speed then
      #|    if result.forward_speed and result.forward_speed > 0 then
      #|      result.forward_speed = math.min(result.forward_speed, profile.vehicle_max_speed)
      #|    end
      #|    if result.backward_speed and result.backward_speed > 0 then
      #|      result.backward_speed = math.min(result.backward_speed, profile.vehicle_max_speed)
      #|    end
      #|  end
      #|end
      #|
      #|-- Resolve which side of the road a way is driven on, most specific source
      #|-- first: the way's own tag, then a driving_side property from
      #|-- --location-dependent-data, then an explicit profile-wide setting, then the
      #|-- driving side index built from the way's coordinates.
      #|--
      #|-- A profile that sets left_hand_driving either way is making a deliberate
      #|-- statement and outranks the index. Leaving it unset is what lets the index
      #|-- answer, which is why the shipped profiles do not set it.
      #|function WayHandlers.driving_side(profile, way, result, data)
      #|   local driving_side = way:get_value_by_key('driving_side')
      #|   if driving_side == nil then
      #|      driving_side = way:get_location_tag('driving_side')
      #|   end
      #|
      #|   if driving_side == 'left' then
      #|      result.is_left_hand_driving = true
      #|      return
      #|   elseif driving_side == 'right' then
      #|      result.is_left_hand_driving = false
      #|      return
      #|   end
      #|
      #|   if profile.properties.left_hand_driving ~= nil then
      #|      result.is_left_hand_driving = profile.properties.left_hand_driving
      #|      return
      #|   end
      #|
      #|   result.is_left_hand_driving = way:is_left_hand_traffic() == true
      #|end
      #|
      #|-- Handle conveying tag on escalators and moving walkways
      #|-- The conveying tag indicates the direction of movement on a conveyor device
      #|-- Only applies to highway=steps (escalators) and highway=footway (moving walkways)
      #|-- conveying=forward: movement in way direction only (block backward unless oneway=no)
      #|-- conveying=backward: movement opposite to way direction only (block forward unless oneway=no)
      #|-- conveying=reversible: movement can go either direction
      #|-- Escalators and moving walkways are directional and block travel in the opposite direction
      #|function WayHandlers.conveying(profile, way, result, data)
      #|  local conveying = way:get_value_by_key("conveying")
      #|
      #|  if not conveying or conveying == "yes" or conveying == "reversible" then
      #|    return
      #|  end
      #|
      #|  local highway = data.highway
      #|  if highway ~= "steps" and highway ~= "footway" then
      #|    return
      #|  end
      #|
      #|  local oneway = data.oneway or way:get_value_by_key("oneway")
      #|  local allow_reverse = oneway == "no"
      #|  if conveying == "forward" then
      #|    -- Block backward travel unless explicitly allowed by oneway=no
      #|    if not allow_reverse then
      #|      result.backward_mode = mode.inaccessible
      #|    end
      #|  elseif conveying == "backward" then
      #|    -- Block forward travel unless explicitly allowed by oneway=no
      #|    if not allow_reverse then
      #|      result.forward_mode = mode.inaccessible
      #|    end
      #|  end
      #|end
      #|
      #|
      #|-- Call a sequence of handlers, aborting in case a handler returns false. Example:
      #|--
      #|-- handlers = Sequence {
      #|--   WayHandlers.tag_prefetch,
      #|--   WayHandlers.default_mode,
      #|--   WayHandlers.blocked_ways,
      #|--   WayHandlers.access,
      #|--   WayHandlers.speed,
      #|--   WayHandlers.names
      #|-- }
      #|--
      #|-- WayHandlers.run(handlers,way,result,data,profile)
      #|--
      #|-- Each method in the list will be called on the WayHandlers object.
      #|-- All handlers must accept the parameteres (profile, way, result, data, relations) and return false
      #|-- if the handler chain should be aborted.
      #|-- To ensure the correct order of method calls, use a Sequence of handler names.
      #|
      #|function WayHandlers.run(profile, way, result, data, handlers, relations)
      #|  for i,handler in ipairs(handlers) do
      #|    if handler(profile, way, result, data, relations) == false then
      #|      return false
      #|    end
      #|  end
      #|end
      #|
      #|return WayHandlers
      #|
    ),
  ),
  (
    "profiles/rasterbot.lua",
    (
      #|-- Rasterbot profile
      #|
      #|api_version = 2
      #|
      #|function setup()
      #|  local raster_path = os.getenv('OSRM_RASTER_SOURCE') or "rastersource.asc"
      #|
      #|  return {
      #|    properties = {
      #|      force_split_edges = true,
      #|      process_call_tagless_node = false,
      #|    },
      #|    
      #|    raster_source = raster:load(
      #|      raster_path,
      #|      0,    -- lon_min
      #|      0.1,  -- lon_max
      #|      0,    -- lat_min
      #|      0.1,  -- lat_max
      #|      5,    -- nrows
      #|      4     -- ncols
      #|    )
      #|  }
      #|end
      #|
      #|-- Minimalist process_ways in order to test source_ and process_segments
      #|function process_way (profile, way, result)
      #|  local highway = way:get_value_by_key("highway")
      #|  local name = way:get_value_by_key("name")
      #|
      #|  if name then
      #|    result.name = name
      #|  end
      #|
      #|  result.forward_mode = mode.cycling
      #|  result.backward_mode = mode.cycling
      #|
      #|  result.forward_speed = 15
      #|  result.backward_speed = 15
      #|end
      #|
      #|function process_segment (profile, segment)
      #|  local sourceData = raster:query(profile.raster_source, segment.source.lon, segment.source.lat)
      #|  local targetData = raster:query(profile.raster_source, segment.target.lon, segment.target.lat)
      #|  io.write("evaluating segment: " .. sourceData.datum .. " " .. targetData.datum .. "\n")
      #|  local invalid = sourceData.invalid_data()
      #|  local scaled_weight = segment.weight
      #|  local scaled_duration = segment.duration
      #|
      #|  if sourceData.datum ~= invalid and targetData.datum ~= invalid then
      #|    local slope = (targetData.datum - sourceData.datum) / segment.distance
      #|    scaled_weight = scaled_weight / (1.0 - (slope * 5.0))
      #|    scaled_duration = scaled_duration / (1.0 - (slope * 5.0))
      #|    io.write("   slope: " .. slope .. "\n")
      #|    io.write("   was weight: " .. segment.weight .. "\n")
      #|    io.write("   new weight: " .. scaled_weight .. "\n")
      #|    io.write("   was duration: " .. segment.duration .. "\n")
      #|    io.write("   new duration: " .. scaled_duration .. "\n")
      #|  end
      #|
      #|  segment.weight = scaled_weight
      #|  segment.duration = scaled_duration
      #|end
      #|
      #|return {
      #|  setup = setup,
      #|  process_way = process_way,
      #|  process_segment = process_segment
      #|}
      #|
    ),
  ),
  (
    "profiles/rasterbotinterp.lua",
    (
      #|-- Rasterbot with interpolation profile
      #|
      #|functions = require('rasterbot')
      #|
      #|functions.process_segment = function(profile, segment)
      #|  local sourceData = raster:interpolate(profile.raster_source, segment.source.lon, segment.source.lat)
      #|  local targetData = raster:interpolate(profile.raster_source, segment.target.lon, segment.target.lat)
      #|  io.write("evaluating segment: " .. sourceData.datum .. " " .. targetData.datum .. "\n")
      #|  local invalid = sourceData.invalid_data()
      #|  local scaled_weight = segment.weight
      #|  local scaled_duration = segment.duration
      #|
      #|  if sourceData.datum ~= invalid and targetData.datum ~= invalid then
      #|    local slope = math.abs(sourceData.datum - targetData.datum) / segment.distance
      #|    io.write("   slope: " .. slope .. "\n")
      #|    io.write("   was weight: " .. segment.weight .. "\n")
      #|    io.write("   was speed: " .. segment.duration .. "\n")
      #|
      #|    scaled_weight = scaled_weight / (1 - (slope * 5))
      #|    io.write("   new weight: " .. scaled_weight .. "\n")
      #|    scaled_duration = scaled_duration / (1 - (slope * 5))
      #|    io.write("   new speed: " .. scaled_duration .. "\n")
      #|  end
      #|  segment.weight = scaled_weight
      #|  segment.duration = scaled_duration
      #|end
      #|
      #|return functions
    ),
  ),
  (
    "profiles/test.lua",
    (
      #|-- Enable calling our lua profile code directly from the lua command line,
      #|-- which makes it easier to debug.
      #|-- We simulate the normal C++ environment by defining the required globals and functions.
      #|
      #|-- Usage:
      #|-- > cd profiles
      #|-- > lua5.1 debug.lua
      #|
      #|
      #|-- for more convenient printing of tables
      #|local pprint = require('lib/pprint')
      #|
      #|-- globals that are normally set from C++
      #|
      #|-- profiles code modifies this table
      #|properties = {}
      #|
      #|-- should match values defined in include/extractor/road_classification.hpp
      #|road_priority_class = {
      #|  motorway = 0,
      #|  trunk = 2,
      #|  primary = 4,
      #|  secondary = 6,
      #|  tertiary = 8,
      #|  main_residential = 10,
      #|  side_residential = 11,
      #|  link_road = 14,
      #|  bike_path = 16,
      #|  foot_path = 18,
      #|  connectivity = 31,
      #|}
      #|
      #|-- should match values defined in include/extractor/travel_mode.hpp
      #|mode = {
      #|  inaccessible = 0,
      #|  driving = 1,
      #|  cycling = 2,
      #|  walking = 3,
      #|  ferry = 4,
      #|  train = 5,
      #|  pushing_bike = 6,
      #|}
      #|
      #|-- input tags, normally extracted from OSM data
      #|local way = {
      #|  highway = 'primary',
      #|  name = 'Main Street',
      #|  --width = '3',
      #|  --maxspeed = '30',
      #|  --['maxspeed:advisory'] = '25',
      #|  --oneway = '-1',
      #|  --service = 'alley',
      #|  --['oneway:bicycle'] = 'yes',
      #|  --junction = 'roundabout',
      #|  --['name:pronunciation'] = 'fuerloong',
      #|  --route = 'ferry',
      #|  --duration = '00:01:00',
      #|  --hov = 'designated',
      #|  --access = 'no'
      #|}
      #|-- tag function normally provided via C++
      #|function way:get_value_by_key(k)
      #|  return self[k]
      #|end
      #|
      #|-- Mock C++ helper functions which are called from LUA.
      #|-- FIXME
      #|-- Debugging LUA code that uses these will not work correctly
      #|-- unless we reimplement themethods in LUA.
      #|
      #|function durationIsValid(str)
      #|  return true
      #|end
      #|
      #|function parseDuration(str)
      #|  return 1
      #|end
      #|
      #|function canonicalizeStringList(str)
      #|  return str
      #|end
      #| 
      #|-- start state of result table, normally set form C++
      #|local result = {
      #|  road_classification = {},
      #|  forward_speed = -1,
      #|  backward_speed = -1,
      #|}
      #|
      #|-- the profile we want to debug
      #|require("car")
      #|
      #|-- call the way function
      #|for i=0,10000,1
      #|do
      #|  way_function(way,result)
      #|end
      #|
    ),
  ),
  (
    "profiles/testbot.lua",
    (
      #|-- Testbot profile
      #|
      #|-- Moves at fixed, well-known speeds, practical for testing speed and travel times:
      #|-- Primary road:  36km/h = 36000m/3600s = 100m/10s
      #|-- Secondary road:  18km/h = 18000m/3600s = 100m/20s
      #|-- Tertiary road:  12km/h = 12000m/3600s = 100m/30s
      #|TrafficSignal = require("lib/traffic_signal")
      #|
      #|api_version = 4
      #|
      #|function setup()
      #|  return {
      #|    properties = {
      #|      continue_straight_at_waypoint = true,
      #|      max_speed_for_map_matching    = 30/3.6, --km -> m/s
      #|      weight_name                   = 'duration',
      #|      process_call_tagless_node     = false,
      #|      u_turn_penalty                = 20,
      #|      traffic_signal_penalty        = 7,     -- seconds
      #|      use_turn_restrictions         = true
      #|    },
      #|
      #|    classes = {"motorway", "toll", "TooWords2"},
      #|
      #|    excludable = {
      #|        {["motorway"] = true},
      #|        {["toll"] = true},
      #|        {["motorway"] = true, ["toll"] = true}
      #|    },
      #|
      #|    default_speed  = 24,
      #|    speeds = {
      #|      primary = 36,
      #|      secondary = 18,
      #|      tertiary = 12,
      #|      steps = 6
      #|    }
      #|  }
      #|end
      #|
      #|function process_node (profile, node, result)
      #|  -- check if node is a traffic light
      #|  result.traffic_lights = TrafficSignal.get_value(node)
      #|  -- TODO: a way to set the penalty value
      #|end
      #|
      #|function process_way (profile, way, result)
      #|  local highway = way:get_value_by_key("highway")
      #|  local toll = way:get_value_by_key("toll")
      #|  local name = way:get_value_by_key("name")
      #|  local oneway = way:get_value_by_key("oneway")
      #|  local route = way:get_value_by_key("route")
      #|  local duration = way:get_value_by_key("duration")
      #|  local maxspeed = tonumber(way:get_value_by_key ( "maxspeed"))
      #|  local maxspeed_forward = tonumber(way:get_value_by_key( "maxspeed:forward"))
      #|  local maxspeed_backward = tonumber(way:get_value_by_key( "maxspeed:backward"))
      #|  local junction = way:get_value_by_key("junction")
      #|
      #|  if name then
      #|    result.name = name
      #|  end
      #|
      #|  result.forward_mode = mode.driving
      #|  result.backward_mode = mode.driving
      #|
      #|  if duration and durationIsValid(duration) then
      #|    result.duration = math.max( 1, parseDuration(duration) )
      #|    result.forward_mode = mode.route
      #|    result.backward_mode = mode.route
      #|  else
      #|    local speed_forw = profile.speeds[highway] or profile.default_speed
      #|    local speed_back = speed_forw
      #|
      #|    if highway == "river" then
      #|      local temp_speed = speed_forw
      #|      result.forward_mode = mode.river_down
      #|      result.backward_mode = mode.river_up
      #|      speed_forw = temp_speed*1.5
      #|      speed_back = temp_speed/1.5
      #|    elseif highway == "steps" then
      #|      result.forward_mode = mode.steps_down
      #|      result.backward_mode = mode.steps_up
      #|    end
      #|
      #|    if maxspeed_forward ~= nil and maxspeed_forward > 0 then
      #|      speed_forw = maxspeed_forward
      #|    else
      #|      if maxspeed ~= nil and maxspeed > 0 and speed_forw > maxspeed then
      #|        speed_forw = maxspeed
      #|      end
      #|    end
      #|
      #|    if maxspeed_backward ~= nil and maxspeed_backward > 0 then
      #|      speed_back = maxspeed_backward
      #|    else
      #|      if maxspeed ~=nil and maxspeed > 0 and speed_back > maxspeed then
      #|        speed_back = maxspeed
      #|      end
      #|    end
      #|
      #|    result.forward_speed = speed_forw
      #|    result.backward_speed = speed_back
      #|  end
      #|
      #|  if oneway == "no" or oneway == "0" or oneway == "false" then
      #|    -- nothing to do
      #|  elseif oneway == "-1" then
      #|    result.forward_mode = mode.inaccessible
      #|  elseif oneway == "yes" or oneway == "1" or oneway == "true" or junction == "roundabout" then
      #|    result.backward_mode = mode.inaccessible
      #|  end
      #|
      #|  if highway == 'motorway' then
      #|      result.forward_classes["motorway"] = true
      #|      result.backward_classes["motorway"] = true
      #|  end
      #|
      #|  if toll == "yes" then
      #|      result.forward_classes["toll"] = true
      #|      result.backward_classes["toll"] = true
      #|  end
      #|
      #|  if junction == 'roundabout' then
      #|    result.roundabout = true
      #|  end
      #|end
      #|
      #|function process_turn (profile, turn)
      #|  if turn.is_u_turn then
      #|    turn.duration = turn.duration + profile.properties.u_turn_penalty
      #|    turn.weight = turn.weight + profile.properties.u_turn_penalty
      #|  end
      #|  if turn.has_traffic_light then
      #|     turn.duration = turn.duration + profile.properties.traffic_signal_penalty
      #|  end
      #|end
      #|
      #|return {
      #|  setup = setup,
      #|  process_way = process_way,
      #|  process_node = process_node,
      #|  process_turn = process_turn
      #|}
      #|
    ),
  ),
  (
    "profiles/turnbot.lua",
    (
      #|-- Testbot, with turn penalty
      #|-- Used for testing turn penalties
      #|
      #|functions = require 'testbot'
      #|
      #|functions.process_turn = function(profile, turn)
      #|  turn.duration = 20 * math.abs(turn.angle) / 180
      #|end
      #|
      #|return functions
    ),
  ),
]
