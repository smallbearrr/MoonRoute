package.path="./mods/?.lua"; package.preload.localmod=function(name) return {name=name} end; print(require("localmod").name)
