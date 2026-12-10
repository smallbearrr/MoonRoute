local t=setmetatable({}, {__tostring=function() return 2.0 end}); print(t,tostring(t))
