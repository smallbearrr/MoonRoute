local ok, err=pcall(string.gsub,"abc","a","%q"); print(ok,err)
