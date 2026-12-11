package.path = "./mods/?.lua"
local Sequence = require("lib/sequence")
print(table.concat(Sequence { "one", "two", "three" }, "/"))
