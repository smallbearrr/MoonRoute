local a={}; local b=setmetatable({}, {__newindex=a}); local c=setmetatable({}, {__newindex=b}); c.x=19; print(a.x,c.x)
