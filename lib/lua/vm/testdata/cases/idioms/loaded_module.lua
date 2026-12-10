local f=assert(load('local M={}; function M.f() return 6 end; return M')); print(f().f())
