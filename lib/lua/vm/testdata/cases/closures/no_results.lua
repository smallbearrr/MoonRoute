local function f() end; print(select('#', f()), select('#', (f()))); local a,b=9,8; a,b=f(); print(a,b)
