local t=setmetatable({}, {__pairs=function() return next,{8,9},nil end}); for k,v in pairs(t) do print(k,v) end
