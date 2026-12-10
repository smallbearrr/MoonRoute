local a=setmetatable({}, {__eq=function(x,y) return true end}); print(a=={}, a==a, a==1, rawequal(a,{}))
