local a=setmetatable({v=1},{__lt=function(x,y) print(x.v,y.v); return false end,__le=function(x,y) print(x.v,y.v); return true end}); local b={v=2}; print(a>b,a>=b)
