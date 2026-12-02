-- Same runner as the main Lua tests.
return dofile((package.path:gsub("%?%.lua$", "")) .. "../lua/runner.lua")
