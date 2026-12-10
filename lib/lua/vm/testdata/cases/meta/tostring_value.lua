local t=setmetatable({n=4}, {__tostring=function(self) return 'value='..self.n end}); print(t,tostring(t))
