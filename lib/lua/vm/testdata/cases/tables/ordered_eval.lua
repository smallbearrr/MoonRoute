local s=''; local function f(x) s=s..x; return x end; local t={f('a'), [f('b')]=f('c'), n=f('d'), f('e')}; print(s, t[1], t.b, t.n, t[2])
