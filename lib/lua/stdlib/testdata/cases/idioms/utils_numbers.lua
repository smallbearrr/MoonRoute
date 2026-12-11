package.path = "./mods/?.lua"
local Utils = require("lib/utils")
print(Utils.is_number("12"), Utils.is_number("2.5"), Utils.is_number("no"))
