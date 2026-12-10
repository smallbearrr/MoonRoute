local t=setmetatable({}, {__pairs=function() return next,{5},nil,99 end}); local i,s,k,x=pairs(t); print(type(i),s[1],k,x)
