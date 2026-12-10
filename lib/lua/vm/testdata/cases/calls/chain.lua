local function first(x) return function(y) return {sum=x+y} end end; print(first(3)(4).sum)
