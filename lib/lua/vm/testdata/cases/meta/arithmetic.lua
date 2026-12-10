local x = setmetatable({}, {__add = function(a, b) return 19 end, __len = function() return 4 end})
print(x + 2, #x)
