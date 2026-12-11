package.path = "./mods/?.lua"
local Utils = require("lib/utils")
print(#Utils.string_list_tokens(""), #Utils.tokenize_common("  \t "))
