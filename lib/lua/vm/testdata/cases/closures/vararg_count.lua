local function f(...) return select('#',...), ... end; print(f(3,nil,5,nil))
