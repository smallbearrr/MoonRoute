local t=setmetatable({3,4},{__len=function() return 99 end}); print(rawlen(t),rawlen('é'),#t)
