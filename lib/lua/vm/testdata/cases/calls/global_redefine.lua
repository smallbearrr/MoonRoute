function a() return b() end; function b() return 1 end; print(a()); function b() return 2 end; print(a())
