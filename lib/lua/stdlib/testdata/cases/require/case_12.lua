package.path="./mods/?.lua"; table.insert(package.searchers,1,function(name) if name=="extra" then return function(n,data) return data..":"..n end,"payload" end end); print(require("extra"))
