local function f() return 2,3 end; local a,b,c=f(),f(); print(a,b,c); a,b,c=f(); print(a,b,c)
