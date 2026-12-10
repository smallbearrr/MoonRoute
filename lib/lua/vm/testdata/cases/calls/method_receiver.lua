local n=0; local t={a=5}; function t:m(x) return self.a+x end; local function get() n=n+1;return t end; print(get():m(3),n)
