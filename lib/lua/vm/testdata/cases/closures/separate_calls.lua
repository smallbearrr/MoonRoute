local function make(x) return function() x=x+1;return x end end; local a,b=make(5),make(9); print(a(),a(),b())
