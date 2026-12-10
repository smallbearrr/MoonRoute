local t={}; local a,b=pcall(assert,false); local c,d=pcall(assert,false,'m'); local e,f=pcall(assert,nil,t); print(a,b,c,d,e,f==t)
