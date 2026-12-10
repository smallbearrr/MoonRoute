local a={x=8}; local b=setmetatable({}, {__index=a}); local c=setmetatable({}, {__index=b}); local d=setmetatable({}, {__index=c}); print(d.x,d.y)
