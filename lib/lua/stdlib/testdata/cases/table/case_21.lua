local ok,e=pcall(table.sort,{1,2,3},function() return true end); print(ok,e)
