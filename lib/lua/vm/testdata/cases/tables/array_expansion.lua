local function f() return 2,3,nil end; local t={1,f()}; print(t[1], t[2], t[3], t[4])
