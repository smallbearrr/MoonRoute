package.path = "./mods/?.lua"
local Utils = require("lib/utils")
print(table.concat(Utils.tokenize_common("alpha beta\tgamma"), ":"))
