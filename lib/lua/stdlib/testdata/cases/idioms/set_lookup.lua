package.path = "./mods/?.lua"
local Set = require("lib/set")
local values = Set { "bus", "car", "taxi" }
print(values.bus, values.car, values.bike)
