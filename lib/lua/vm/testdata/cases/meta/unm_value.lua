local t=setmetatable({v=4}, {__unm=function(self) return -self.v end,__bnot=function(self) return ~self.v end}); print(-t, ~t)
