local function iter(state,k) k=k+1; if k<=state then return k,k*k end end; for a,b in iter,3,0 do print(a,b) end
