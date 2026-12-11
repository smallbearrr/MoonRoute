local ok,e=pcall(dofile,"missing.lua"); print(ok,e:match("^[^:]+"))
