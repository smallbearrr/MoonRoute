local function check(name, condition)
  assert(condition, name)
  print(name)
end
local input = new_node({})
local copy = input
check("userdata equality", input == copy and input ~= new_node({}))
check("userdata tostring", tostring(input):match("^Node: 0x%x+$") ~= nil)
local id = raster:load("grid",0,1,0,1,4,4)
local sample = raster:query(id,0.25,0)
check("raster datum", sample.datum == 25)
check("raster static dot call", sample.invalid_data() == RasterDatum.invalid_data())
local next_sample = sources:interpolate(id,0.5,0)
check("raster interpolate", next_sample.datum == 50)
local ok, err = pcall(function() return input:has_key(42) end)
check("host method errors caught by Lua", not ok and err == "bad argument #1 to 'has_key' (string expected, got number)")
check("global properties", type(properties) == "userdata")
properties.weight_precision = 2
check("profile max weight", properties.max_turn_weight == 327.67)
