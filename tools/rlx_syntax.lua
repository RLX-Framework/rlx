-- Syntax check of Lua files: lua tools\rlx_syntax.lua <file listing one path per line>
-- Loads every file without running it; exit code 1 if one does not compile.
local bad, n = 0, 0
for path in io.lines(arg[1]) do
  if path ~= "" then
    n = n + 1
    local f, err = loadfile(path)
    if not f then bad = bad + 1; print("syntax error: " .. err) end
  end
end
print(("Lua syntax: %d files, %d error(s)"):format(n, bad))
os.exit(bad == 0 and 0 or 1)
