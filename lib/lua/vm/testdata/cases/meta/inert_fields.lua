local t=setmetatable({3},{__mode='kv',__gc=function() error('unused') end}); print(getmetatable(t).__mode,t[1])
