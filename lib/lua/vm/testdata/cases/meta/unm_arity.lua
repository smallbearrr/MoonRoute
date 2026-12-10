local t=setmetatable({}, {__unm=function(...) return select('#',...) end,__bnot=function(...) return select('#',...) end}); print(-t, ~t)
