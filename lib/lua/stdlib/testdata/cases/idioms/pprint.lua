package.path = "./mods/?.lua"
local pprint = require("lib/pprint")
print(pprint.pformat({ z = 1, a = { x = true }, [3] = "three" }))
