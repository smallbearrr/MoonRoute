local function f() return 8,9 end; local function g() return (f()) end; print(select('#',g()),g())
