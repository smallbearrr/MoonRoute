local t=setmetatable({}, {__add=function() return 7 end}); print(t+"a")
