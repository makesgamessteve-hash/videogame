-- Minimal busted-style test runner used by `bytestorm --test <dir>`.
-- Test files call describe/it/expect, which are globals while a file runs.
local M = {}

local function fmt(v)
  if type(v) == "string" then return string.format("%q", v) end
  return tostring(v)
end

local function expect(actual)
  local e = {}
  function e.to_be(expected)
    if actual ~= expected then error("expected " .. fmt(expected) .. ", got " .. fmt(actual), 2) end
  end
  function e.to_be_near(expected, eps)
    eps = eps or 1e-6
    if math.abs(actual - expected) > eps then
      error("expected ~" .. fmt(expected) .. ", got " .. fmt(actual), 2)
    end
  end
  function e.to_be_truthy()
    if not actual then error("expected truthy, got " .. fmt(actual), 2) end
  end
  function e.to_be_falsy()
    if actual then error("expected falsy, got " .. fmt(actual), 2) end
  end
  function e.to_fail(pattern)
    local ok, err = pcall(actual)
    if ok then error("expected an error", 2) end
    if pattern and not tostring(err):find(pattern) then
      error("error " .. fmt(err) .. " does not match " .. fmt(pattern), 2)
    end
  end
  return e
end

function M.run(files)
  local passed, failed = 0, 0
  local prefix = {}
  _G.expect = expect
  _G.describe = function(name, fn)
    prefix[#prefix + 1] = name
    fn()
    prefix[#prefix] = nil
  end
  _G.it = function(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    local full = table.concat(prefix, " > ") .. " > " .. name
    if ok then
      passed = passed + 1
    else
      failed = failed + 1
      print("FAIL " .. full .. "\n  " .. tostring(err))
    end
  end
  for _, f in ipairs(files) do
    local chunk, err = loadfile(f)
    if not chunk then
      failed = failed + 1
      print("FAIL loading " .. f .. ": " .. err)
    else
      local ok, e = xpcall(chunk, debug.traceback)
      if not ok then
        failed = failed + 1
        print("FAIL running " .. f .. ": " .. e)
      end
    end
  end
  print(string.format("lua tests: %d passed, %d failed", passed, failed))
  return failed
end

return M
