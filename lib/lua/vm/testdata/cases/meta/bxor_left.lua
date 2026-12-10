local a=setmetatable({value=1},{__bxor=function(x,y) print(x.value,y.value); return true end}); local b={value=2}; print(a ~ b)
