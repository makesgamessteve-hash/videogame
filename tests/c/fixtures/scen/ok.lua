return function()
  coroutine.yield(2)
  assert(require("main"))
  coroutine.yield()
end
