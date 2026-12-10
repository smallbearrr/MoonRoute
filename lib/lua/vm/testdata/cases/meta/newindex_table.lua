local store={}; local t=setmetatable({}, {__newindex=store}); t.x=4; print(store.x, t.x)
