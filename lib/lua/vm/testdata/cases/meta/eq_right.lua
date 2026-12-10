local a=setmetatable({}, {__eq=function(x,y) return x.tag==7 end}); print(({tag=7})==a, ({tag=3})==a)
