        functions = require('testbot')

        functions.process_segment = function (profile, segment)
            print('segment forward ' .. tostring(segment.flags.forward) .. ' backward ' .. tostring(segment.flags.backward))
        end

        return functions
