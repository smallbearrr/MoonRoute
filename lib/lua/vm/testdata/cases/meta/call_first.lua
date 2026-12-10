local t=setmetatable({x=3}, {__call=function(self,x,y) return self.x + x, y end}); print(t(5,9))
