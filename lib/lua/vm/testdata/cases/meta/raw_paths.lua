local t=setmetatable({}, {__index=function() return 1 end,__newindex=function() error('setter') end}); print(t.x, rawget(t,'x')); rawset(t,'x',2); print(t.x)
