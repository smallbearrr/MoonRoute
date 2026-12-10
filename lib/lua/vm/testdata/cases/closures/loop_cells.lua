local f={}; for i=1,3 do local x=i*2; f[i]=function() return i,x end end; for i=1,3 do print(f[i]()) end
