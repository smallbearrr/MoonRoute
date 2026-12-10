local t={}; local a,b=pcall(error,t); local c,d=pcall(error); print(a,b==t,c,d)
