local function make()
  local n = 0
  return function() n = n + 1; return n end
end
local f = make()
print(f(), f())
