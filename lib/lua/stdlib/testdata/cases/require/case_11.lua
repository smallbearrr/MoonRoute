local ok,e=pcall(require,"missing.name"); print(ok,e:match("^[^\n]+"))
