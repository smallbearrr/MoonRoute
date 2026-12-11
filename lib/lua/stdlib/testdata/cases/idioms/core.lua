package.path = "./mods/?.lua"

local Set = require("lib/set")
_G.Set = Set
local values = Set { "apple", "pear" }
print(values.apple, values.orange)

local Sequence = require("lib/sequence")
local sequence = Sequence { "north", "south" }
print(table.concat(sequence, ","))

local Utils = require("lib/utils")
print(table.concat(Utils.string_list_tokens("a; b ;c"), "|"))
print(table.concat(Utils.tokenize_common("a,b (c);d"), "|"))
print(Utils.is_number("12.5"), Utils.is_number("x"))

Set = Set
local Measure = require("lib/measure")
print(Measure.parse_value_speed("50 mph"), Measure.parse_value_speed("30"))
print(Measure.parse_value_meters("3'6\""), Measure.parse_value_meters("2,5"))
print(Measure.parse_value_meters("x"))

