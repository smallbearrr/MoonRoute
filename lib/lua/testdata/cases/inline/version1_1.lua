          api_version = 1

          -- set profile properties
          properties.max_speed_for_map_matching      = 180/3.6
          properties.use_turn_restrictions           = true
          properties.continue_straight_at_waypoint   = true
          properties.weight_name                     = 'test_version1'
          properties.weight_precision                = 2

          assert(properties.max_turn_weight == 327.67)

          function node_function (node, result)
            print(node, result)
            print ('node_function ' .. node:id())
          end

          function way_function(way, result)
            result.name = way:get_value_by_key('name')
            result.weight = 10
            result.forward_mode = mode.driving
            result.backward_mode = mode.driving
            result.forward_speed = 36
            result.backward_speed = 36
            print ('way_function ' .. way:id() .. ' ' .. result.name)
          end

          function turn_function (turn)
            print('turn_function', turn.angle, turn.turn_type, turn.direction_modifier, turn.has_traffic_light)
            turn.weight = turn.angle == 0 and 0 or 4.2
            turn.duration = turn.weight
          end

          function segment_function (segment)
              print ('segment_function ' .. segment.source.lon .. ' ' .. segment.source.lat)
          end
