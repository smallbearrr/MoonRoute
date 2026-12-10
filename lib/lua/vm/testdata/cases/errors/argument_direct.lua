local function a() type() end
local function b() tostring() end
local function c() tonumber() end
local function d() ipairs() end
local function e() setmetatable(1,{}) end
local function f() select(0) end
print(pcall(a)); print(pcall(b)); print(pcall(c)); print(pcall(d)); print(pcall(e)); print(pcall(f))
