local t=setmetatable({present=8},{__index=function(self,k) return k..self.present end}); print(t.present, t.absent)
