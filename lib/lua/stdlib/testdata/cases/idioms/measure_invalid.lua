package.path = "./mods/?.lua"
Set = require("lib/set")
local Measure = require("lib/measure")
print(Measure.parse_value_speed("walk"), Measure.parse_value_meters("unknown"))
