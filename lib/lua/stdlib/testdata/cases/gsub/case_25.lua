local ok, err=pcall(string.gsub,"x",".",function() return true end); print(ok,err)
