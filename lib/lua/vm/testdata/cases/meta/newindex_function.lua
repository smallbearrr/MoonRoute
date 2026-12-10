local t=setmetatable({x=1},{__newindex=function(self,k,v) rawset(self,k,v*2) end}); t.x=3; t.y=5; print(t.x,t.y)
