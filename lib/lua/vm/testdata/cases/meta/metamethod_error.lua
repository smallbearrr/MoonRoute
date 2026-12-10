local t=setmetatable({}, {__index=function() error('getter failed') end}); print(pcall(function() return t.x end))
