package.path = "./mods/?.lua"
Set = require("lib/set")
local Measure = require("lib/measure")
print(Measure.parse_value_meters("3'6\""), Measure.parse_value_meters("2.5 m"))
