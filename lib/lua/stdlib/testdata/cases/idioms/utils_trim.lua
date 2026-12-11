package.path = "./mods/?.lua"
local Utils = require("lib/utils")
print(table.concat(Utils.string_list_tokens(" first ; second ;third "), "|"))
