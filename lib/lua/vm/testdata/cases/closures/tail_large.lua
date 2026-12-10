local function f(n, s) if n==0 then return s, n end; return f(n-1,s+1) end; print(f(100000,0))
