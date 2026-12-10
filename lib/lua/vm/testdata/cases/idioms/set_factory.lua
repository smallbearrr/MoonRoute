local function Set(list) local set={}; for _,v in ipairs(list) do set[v]=true end; return set end; local s=Set{'a','b'}; print(s.a,s.b,s.c)
