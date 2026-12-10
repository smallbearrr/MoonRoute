local env={n=4}; local f=assert(load('n=n+1; return n', '@env.lua', 't', env)); print(f(),env.n,n)
