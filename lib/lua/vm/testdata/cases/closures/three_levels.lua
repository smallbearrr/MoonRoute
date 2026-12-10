local n=2; local function a() return function() return function() n=n+1;return n end end end; local f=a()(); print(f(),f())
