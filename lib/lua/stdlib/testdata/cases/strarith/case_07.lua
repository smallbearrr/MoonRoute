local t=setmetatable({}, {__add=function(a,b) return "table:"..b end}); print(t+"x")
