local t=setmetatable({}, {__metatable='sealed'}); print(getmetatable(t)); print(pcall(setmetatable,t,{}))
