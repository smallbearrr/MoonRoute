local input = arg[1] == "-" and io.stdin or assert(io.open(arg[1], "rb"))
local source = assert(input:read("a"))
local _, message = load(source, "=input")
print(message or "ok")
