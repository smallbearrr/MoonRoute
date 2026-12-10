local t={red=3,green=4,blue=5}; local sum=0; for k,v in pairs(t) do sum=sum+v; t[k]=nil end; print(sum, next(t))
