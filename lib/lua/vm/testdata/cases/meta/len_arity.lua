local t=setmetatable({11,22},{__len=function(...) return select('#',...) end}); print(#t,rawlen(t))
