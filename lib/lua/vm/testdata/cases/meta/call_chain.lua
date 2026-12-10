local outer={x=7}; local inner=setmetatable({x=4},{__call=function(a,b,c) return a.x,b.x,c end}); setmetatable(outer,{__call=inner}); print(outer(3))
