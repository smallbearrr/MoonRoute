local t=setmetatable({}, {__index=function(_,k) if k<4 then return k*3 end end}); for k,v in ipairs(t) do print(k,v) end
