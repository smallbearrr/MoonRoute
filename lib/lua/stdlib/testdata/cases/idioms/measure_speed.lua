package.path = "./mods/?.lua"
Set = require("lib/set")
local Measure = require("lib/measure")
print(Measure.parse_value_speed("50 mph"), Measure.parse_value_speed("30 mp/h"))
