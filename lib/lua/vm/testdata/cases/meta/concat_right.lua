local a={value=1}; local b=setmetatable({value=2},{__concat=function(x,y) print(x.value,y.value); return true end}); print(a .. b)
