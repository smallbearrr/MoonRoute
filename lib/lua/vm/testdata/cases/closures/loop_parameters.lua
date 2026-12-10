local f={}; for k,v in ipairs({4,9}) do f[k]=function() return k,v end end; print(f[1]()); print(f[2]())
