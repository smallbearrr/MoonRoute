package.path = "./mods/?.lua"
Set = require("lib/set")
local Measure = require("lib/measure")
print(Measure.parse_value_kilograms("1000 kg"), Measure.parse_value_kilograms("100 lbs"))
