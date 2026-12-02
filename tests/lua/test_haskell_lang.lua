local cart = require("kite.cart")

local function boot(src, levels)
  local m = bs.kite_new()
  local info = { title = "t", levels = levels and { "a" } or nil, things = levels and levels.things or nil,
                 tiles = { ["."] = { sprite = 0 }, ["#"] = { sprite = 1, solid = true } } }
  local ok, err, line = cart.boot(m, { info = info, levels = levels and { a = levels.a } or {}, lang = "haskell" }, src)
  return m, ok, err, line
end

local function errors(cases)
  for _, case in ipairs(cases) do
    local m, ok, err = boot(case[1])
    if ok then
      for _ = 1, 3 do m:frame({}) end
      m:load("python", "x = _hforce(hs_main)\n")
      m:frame({})
      local st, e = m:status()
      ok, err = st ~= "error", e
    end
    if ok then error("expected an error for:\n" .. case[1]) end
    if not tostring(err):find(case[2], 1, true) then error("wrong error '" .. tostring(err) .. "' for:\n" .. case[1]) end
  end
end

-- The same program compiled with GHC 9.4 printed exactly GHC_OUTPUT.
local PROGRAM = [==[
infixl 6 |+|
(|+|) :: Int -> Int -> Int
a |+| b = a * 10 + b

data Shape2 = Sq Int | Rect Int Int | Dot deriving (Show, Eq, Ord)
data Tree = Leaf | Node Tree Int Tree deriving Show

insert :: Int -> Tree -> Tree
insert x Leaf = Node Leaf x Leaf
insert x t@(Node l v r)
  | x < v = Node (insert x l) v r
  | x > v = Node l v (insert x r)
  | otherwise = t

toList :: Tree -> [Int]
toList Leaf = []
toList (Node l v r) = toList l ++ [v] ++ toList r

area :: Shape2 -> Int
area s = case s of
  Sq n | n > 100 -> 0
       | otherwise -> n * n
  Rect w h -> w * h
  Dot -> 1

classify :: Int -> String
classify 0 = "zero"
classify (-1) = "minus one"
classify n
  | even n = "even"
  | otherwise = "odd"

firstWord :: String -> String
firstWord "" = "empty"
firstWord ('h':_) = "starts with h"
firstWord s = s

collatz :: Int -> Int
collatz n = go n 0
  where
    go 1 acc = acc
    go m acc
      | even m = go (m `div` 2) (acc + 1)
      | otherwise = go (3 * m + 1) (acc + 1)

isEven', isOdd' :: Int -> Bool
isEven' 0 = True
isEven' n = isOdd' (n - 1)
isOdd' 0 = False
isOdd' n = isEven' (n - 1)

fibs :: [Int]
fibs = 0 : 1 : zipWith (+) fibs (tail fibs)

pairSum :: (Int, Int) -> Int
pairSum (a, b) = a + b

results :: [String]
results =
  [ show (map (+ 1) [1, 2, 3], map (10 -) [1, 2], map (`div` 2) [7, 9], (subtract' 3) 10)
  , show (1 |+| 2 |+| 3, (negate . abs) (-5), sum $ map (* 2) [1 .. 4])
  , show (toList (foldr insert Leaf [5, 2, 8, 1, 9, 2]), area (Sq 4), area (Sq 200), area (Rect 2 3), area Dot)
  , show (map classify [0, -1, 4, 7], firstWord "", firstWord "hello", firstWord "kite")
  , show (collatz 27, isEven' 10, isOdd' 7, take 10 fibs, fibs !! 30)
  , show ([x * y | x <- [1 .. 3], let y = x + 1, odd x], [(a, b) | a <- "ab", b <- [True, False]])
  , show ([10, 8 .. 1], [1, 4 .. 12], take 5 (iterate (* 2) 1), take 7 (cycle [1, 2, 3]), replicate 3 'x')
  , show (let (q, r) = 17 `divMod'` 5 in (q, r), quot (-7) 2, rem (-7) 2, div (-7) 2, mod (-7) 2)
  , show (7 / 2, fromIntegral (3 :: Int) / 2 :: Double, truncate (-2.7 :: Double), round (2.5 :: Double), round (3.5 :: Double), floor (-2.5 :: Double), ceiling (2.1 :: Double))
  , show (sqrt 16 :: Double, 2 ^ (10 :: Int) :: Int, 2 ** 0.5 :: Double, pi > (3 :: Double), atan2 1 1 > (0 :: Double))
  , show (maximum [3, 9, 2], minimum "kite", max "abc" "abd", compare' [1, 2] [1, 3], Sq 3 == Sq 3, Sq 3 /= Rect 1 1, Dot > Sq 9)
  , show (lookup 2 [(1, "a"), (2, "b")], lookup 9 [(1, "a")], maybe 0 (+ 1) (Just 5), fromMaybe 7 Nothing, map Just [1, 2])
  , show (zip [1, 2, 3] "ab", unzip [(1, 'a'), (2, 'b')], unwords ["kite", "16"], reverse [1, 2, 3], last [1, 2, 3], init [1, 2, 3])
  , show (takeWhile (< 3) [1 ..], dropWhile even [2, 4, 5, 6], splitAt 2 "kite", any odd [2, 4], all even [2, 4], and [], or [True])
  , show (elem 3 [1, 2, 3], notElem 'z' "kite", product [1 .. 5], concat [[1], [2, 3]], concatMap (replicate 2) "ab", null [], length "kite")
  , show (Left 1 :: Either Int String, [Right "ok" :: Either Int String], pairSum (3, 4), (\(a, b) c -> a + b + c) (1, 2) 3)
  , show (foldl (-) 10 [1, 2], foldr (-) 10 [1, 2], filter (\c -> c /= 'i') "kite", seq (1 :: Int) "seq", Node Leaf (-3) Leaf)
  , show (1.0e7 :: Double, 0.01 :: Double, 123.456 :: Double, 1 / 3 :: Double, 9999999.5 :: Double)
  , show (-0.5 :: Double, '\'', '\\', "a\nb")
  , show ("tab\tand \"quotes\"", 'q', -1.5 :: Double, [Just (-2)], (1, 'c', "s", 2.0 :: Double), [[1], []])
  ]
  where
    subtract' a b = b - a
    divMod' a b = (a `div` b, a `mod` b)
    compare' a b = if a < b then "LT" else if a > b then "GT" else "EQ"
    fromMaybe d Nothing = d
    fromMaybe _ (Just x) = x
]==]
local GHC_OUTPUT = [==[
([2,3,4],[9,8],[3,4],7)
(123,-5,20)
([1,2,5,8,9],16,0,6,1)
(["zero","minus one","even","odd"],"empty","starts with h","kite")
(111,True,True,[0,1,1,2,3,5,8,13,21,34],832040)
([2,12],[('a',True),('a',False),('b',True),('b',False)])
([10,8,6,4,2],[1,4,7,10],[1,2,4,8,16],[1,2,3,1,2,3,1],"xxx")
((3,2),-3,-1,-4,1)
(3.5,1.5,-2,2,4,-3,3)
(4.0,1024,1.4142135623730951,True,True)
(9,'e',"abd","LT",True,True,True)
(Just "b",Nothing,6,7,[Just 1,Just 2])
([(1,'a'),(2,'b')],([1,2],"ab"),"kite 16",[3,2,1],3,[1,2])
([1,2],[5,6],("ki","te"),False,True,True,True)
(True,True,120,[1,2,3],"aabb",True,4)
(Left 1,[Right "ok"],7,6)
(7,9,"kte","seq",Node Leaf (-3) Leaf)
(1.0e7,1.0e-2,123.456,0.3333333333333333,9999999.5)
(-0.5,'\'','\\',"a\nb")
("tab\tand \"quotes\"",'q',-1.5,[Just (-2)],(1,'c',"s",2.0),[[1],[]])
]==]

describe("KITE Haskell", function()
  it("computes exactly what GHC computes", function()
    local m, ok, err, line = boot(PROGRAM)
    if not ok then error(tostring(err) .. " (line " .. tostring(line) .. ")") end
    m:frame({})
    m:load("python", "out = []\nfor s in _hlist(hs_results):\n    out.append(_hstr(s))\nres = '\\n'.join(out) + '\\n'\n")
    m:frame({})
    local st, e = m:status()
    if st == "error" then error(e) end
    expect(m:global("res")).to_be(GHC_OUTPUT)
  end)

  it("plays through the Game Kit", function()
    local m, ok, err, line = boot([[
import Kite
data World = World Int Bool
initial :: World
initial = World 0 False
step :: Input -> World -> World
step (Input l r u d a b x y) (World n _) = World (n + 1) (a || l || r || u || d || b || x < 0 || y < 0)
view :: World -> [Shape]
view (World n _) = [Circle 10 10 3 8, Box 1 1 2 2 3, Text (show n) 0 0 7, Line 0 0 5 5 9]
picture :: Int -> [Shape]
picture f = [Box 0 0 1 1 (f `mod` 16)]
start :: Int -> [Effect]
start n = [Say "hi", SetSpeed 1.5, SetHearts 5, Background 2, AddScore 1, Spawn "c" 2 1]
enemy :: Double -> Move
enemy d = if d < 2 then Chase 1.0 else if d < 100 then Wander 0.5 else Stay
collect :: String -> [Effect]
collect name = [AddScore 10, Say name]
defeat :: String -> [Effect]
defeat _ = [AddScore 100]
]], { a = { rows = { "#######", "#Pcs..#", "#.....#", "#######" } }, things = {
      P = { type = "player", name = "You", sprite = 0, hp = 3, speed = 1 },
      c = { type = "loot", name = "Coin", sprite = 1, value = 1 },
      s = { type = "enemy", name = "Slime", sprite = 2, hp = 1, speed = 0.5, power = 0 } } })
    if not ok then error(tostring(err) .. " (line " .. tostring(line) .. ")") end
    for i = 1, 90 do m:frame({ false, true, false, false, i % 10 == 0 }) end
    local st, e = m:status()
    if st == "error" then error(e) end
    m:load("python", "sp = player.speed\nhp = player.max_hp\nsc = game.score\nbg = game.background\nw = _hstr(_hshow(_hforce(hs_world)))\npx = player.x\nmsg = game.message\n")
    m:frame({})
    expect(m:global("sp")).to_be(1.5)
    expect(m:global("hp")).to_be(5)
    expect(m:global("bg")).to_be(2)
    expect(m:global("sc") >= 11).to_be(true)
    expect(m:global("w"):match("^World %d+ True$") ~= nil).to_be(true)
  end)

  it("lets enemies use the default brain without an enemy function", function()
    local m, ok = boot("import Kite\nstart :: Int -> [Effect]\nstart _ = []\n",
      { a = { rows = { "P.s" } }, things = { P = { type = "player", name = "You", sprite = 0, hp = 3, speed = 1 },
        s = { type = "enemy", name = "Slime", sprite = 2, hp = 1, speed = 0.5, power = 0 } } })
    expect(ok).to_be(true)
    for _ = 1, 30 do m:frame({}) end
    expect((m:status())).to_be("running")
  end)

  it("runs long loops in constant space and has Data.Array (same output as GHC)", function()
    local m, ok, err = boot([==[
import Kite
import Data.Array
grid :: Array Int Char
grid = listArray (1, 5) "kite!"

results :: [String]
results =
  [ show (sum [1 .. 5000 :: Int], length (replicate 3000 'x'), foldl (+) 0 [1 .. 4000 :: Int])
  , show (elem 2999 [1 .. 3000 :: Int], any (> 2999) [1 .. 3000 :: Int], all (< 3001) [1 .. 3000 :: Int], or (map (== 0) [1 .. 3000 :: Int]))
  , show (grid ! 1, grid ! 5, bounds grid, elems (grid // [(2, 'I'), (5, '?')]), elems grid)
  , show (listArray (0, 2) [[1], [], [2, 3]] :: Array Int [Int], bounds (listArray (1, 0) [] :: Array Int Int), Just grid)
  , show (sum (elems (foldl (\a i -> a // [(i `mod` 10, a ! (i `mod` 10) + i)]) (listArray (0, 9) (replicate 10 0)) [1 .. 2000 :: Int])))
  ]
]==])
    expect(ok and true or err).to_be(true)
    m:budget(10000000) -- well past the 200 calls deep a non-tail loop could go
    m:frame({})
    m:load("python", "out = []\nfor s in _hlist(hs_results):\n    out.append(_hstr(s))\nres = '\\n'.join(out) + '\\n'\n")
    m:frame({})
    expect(m:global("res")).to_be([[
(12502500,3000,8002000)
(True,True,True,False)
('k','!',(1,5),"kIte?","kite!")
(array (0,2) [(0,[1]),(1,[]),(2,[2,3])],(1,0),Just (array (1,5) [(1,'k'),(2,'i'),(3,'t'),(4,'e'),(5,'!')]))
2001000
]])
    errors({
      { "import Data.Array\nmain = listArray (0, 3) [1, 2] ! 0", "needs 4 elements but got 2" },
      { "import Data.Array\nmain = listArray (0, 1) [1, 2] ! 2", "outside 0..1" },
      { "import Data.Array\nmain = elems (listArray (0, 1) [1, 2] // [(-1, 0)])", "outside 0..1" },
      { "import Data.Array\nmain = listArray (0, 1) \"ab\" ! True", "expected" },
    })
    for _, case in ipairs({ { "_hindex(1, 2)", "! needs an array" }, { "_hbounds()", "bounds needs 1 arguments" },
                            { "_hlistarray(1)", "listArray needs 2 arguments" }, { "_hlistarray(1, None)", "(first, last)" },
                            { "_hlistarray(_hforce(hs_bad), None)", "whole numbers" }, { "_hlistarray(_hforce(hs_huge), None)", "too big" },
                            { "_hupdate(_hforce(hs_grid), _hl([1]))", "(place, value)" } }) do
      local m2 = boot("import Data.Array\ngrid :: Array Int Int\ngrid = listArray (0, 0) [0]\nbad :: (Double, Int)\nbad = (1.5, 2)\n" ..
                      "huge :: (Int, Int)\nhuge = (0, 9999999)\n")
      m2:frame({})
      m2:load("python", "x = " .. case[1] .. "\n")
      m2:frame({})
      local st, e = m2:status()
      expect(st).to_be("error")
      expect(tostring(e):find(case[2], 1, true) ~= nil).to_be(true, e)
    end
  end)

  it("runs a KITE-32 app: shapes, texts in the player's language and sounds", function()
    local m = bs.kite_new()
    local info = { title = "t", machine = "kite32", strings = { en = { hi = "Hello", you = " you" }, de = { hi = "Hallo", you = " du" } } }
    local ok, err = cart.boot(m, { info = info, levels = {}, lang = "haskell" }, [[
import Kite
appStart :: Int -> Int
appStart best = best
appStep :: Pad -> Int -> Int
appStep p n = if pressed bA p then n + 1 else n
appBest :: Int -> Int
appBest n = n
appDraw :: Int -> [Shape]
appDraw n = [Fill 1, Phrase ["@hi", "@you", "!" ++ show n] 2 2 7, Label "hi" "" 2 20 7, Tone 440 5 1, Gore 0 40 40]
]])
    expect(ok and true or err).to_be(true)
    for i = 1, 6 do m:frame({ false, false, false, false, i % 2 == 1 }) end -- (the first frame starts the program)
    local st, e = m:status()
    expect(st == "error" and e or "fine").to_be("fine")
    expect(m:global("app_world")).to_be(2)
    expect(m:global("_save").best).to_be(2)
    local tex, lit = m:screen(), 0
    for x = 0, 60 do if bs.texture_get(tex, x, 5) ~= bs.texture_get(tex, 0, 0) then lit = lit + 1 end end
    expect(lit > 5).to_be(true) -- "Hello you!2" was drawn
  end)

  it("draws a Strip: a row of sprites 16 pixels apart, skipping gaps", function()
    local m = bs.kite_new()
    local sheet = bs.texture_new(128, 16)
    for y = 0, 15 do for x = 0, 15 do bs.texture_set(sheet, x, y, 0xFF0000FF) end end
    local ok, err = cart.boot(m, { info = { title = "t", machine = "kite32" }, levels = {}, lang = "haskell", sprites = bs.png_encode(sheet) }, [[
import Kite
appStart :: Int -> Int
appStart best = best
appStep :: Pad -> Int -> Int
appStep _ n = n
appDraw :: Int -> [Shape]
appDraw _ = [Fill 0, Strip [0, -1, 0] (-20) 10, Strip [0] 400 10]
]])
    expect(ok and true or err).to_be(true)
    for _ = 1, 3 do m:frame({}) end
    expect(m:status()).to_be("running")
    local tex = m:screen()
    local bg = bs.texture_get(tex, 0, 0)
    expect(bs.texture_get(tex, 5, 12)).to_be(bg)            -- the first sprite (x -20) is off the screen, -4 is a gap
    expect(bs.texture_get(tex, 15, 12) ~= bg).to_be(true)   -- the third one sits at x 12
    expect(bs.texture_get(tex, 30, 12)).to_be(bg)
  end)

  it("builds and partly applies wide constructors and functions", function()
    local m, ok, err = boot([[
import Kite
data W = W Int Int Int Int Int Int Int Int Int Int Int Int Int
f :: Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int
f a b c d e g i j k l = a + b + c + d + e + g + i + j + k + l
sumW :: W -> Int
sumW (W a b c d e g i j k l n o p) = a + b + c + d + e + g + i + j + k + l + n + o + p
main = sum (map sumW (map (W 1 2 3 4 5 6 7 8 9 10 11 12) [13])) + sum (map (f 1 2 3 4 5 6 7 8 9) [10])
]])
    expect(ok and true or err).to_be(true)
    m:frame({})
    m:load("python", "x = _hforce(hs_main)\n")
    m:frame({})
    expect(m:global("x")).to_be(91 + 55)
  end)

  it("explains mistakes kindly", function()
    errors({
      { "x = 1\n\ty = 2", "spaces, not tabs" },
      { "{- never closed", "never closed" },
      { 'x = "abc', "closing" },
      { "x = 'ab'", "exactly one letter" },
      { "x = 'a", "closing '" },
      { "x = 1 $% 2", "I don't know '$%'" },
      { "import Data.List", "Only 'import Kite' and 'import Data.Array'" },
      { "class Foo a where", "not supported" },
      { "main = do\n  x", "do is not supported" },
      { "data T = T { a :: Int }", "Record syntax" },
      { "data t = T", "type's name" },
      { "data T = t", "constructor name" },
      { "data T = A Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int", "at most 16 fields" },
      { "data T = A\ndata T = B", "defined twice" },
      { "data T = A\ndata U = A", "defined twice" },
      { "type t = Int", "type's name" },
      { "f :: Foo\nf = 1", "I don't know the type 'Foo'" },
      { "f :: Maybe\nf = 1", "needs 1 type argument" },
      { "f :: Monad m => m Int\nf = 1", "not available" },
      { "f :: Int\nf = True", "expected Int but got Bool" },
      { "f :: a -> a\nf x = x + 1", "number" },
      { "f :: a -> Int\nf x = x", "too general" },
      { "f :: Int\ng :: Int\nf = 1", "has a type signature but no definition" },
      { "f :: Int\nf :: Int\nf = 1", "two type signatures" },
      { "f = 1\ng = 2\nf = 3", "defined twice" },
      { "f 0 = 1\nf x y = 2", "same number of arguments" },
      { "x = y", "I don't know 'y'" },
      { "x = Foo", "constructor 'Foo'" },
      { "f (Foo x) = x", "constructor 'Foo'" },
      { "f (Just x y) = x", "needs 1 field" },
      { "x = 1 + True", "not a number" },
      { "x = 1 2", "can't take an argument" },
      { "x = True 2", "not a function" },
      { "f x = x x", "infinite" },
      { "x = if 1 then 2 else 3", "if's test" },
      { "x = (1, 2, 3, 4, 5, 6, 7, 8, 9)", "at most 8 parts" },
      { "x = [1, True]", "list element" },
      { "x = case 1 of\n  True -> 1", "case pattern" },
      { "f :: Int -> Int\nf x | x = 1", "expected Int -> Int but got Bool" },
      { "x = let y = 1 in", "missing" },
      { "x = (1 +", "missing" },
      { "x = \\ -> 1", "at least one parameter" },
      { "1 = 2", "At the top level" },
      { "(+) a b = 1", "built in" },
      { "infixl 6 1", "Expected an operator" },
      { "x = )", "didn't expect ')'" },
      { "start :: Int\nstart = 1", "start must have the type" },
      { "initial = 1", "all three" },
      { "data W = W\ninitial = W\nstep _ w = w\nview :: W -> Int\nview _ = 1", "view must have the type" },
      { "data W = W\ninitial = W\nstep :: Int -> W -> W\nstep _ w = w\nview _ = []", "step must have the type" },
      { "main = head []", "head of an empty list" },
      { "main = let x = x + 1 in x", "needs itself" },
      { "f :: Int -> Int\nf 1 = 2\nmain = f 3", "No pattern matches in f" },
      { "main = case 3 of\n  1 -> 2", "No pattern matches in case" },
      { 'main = error "boom"', "boom" },
      { "main = 1 `div` 0", "zero" },
    })
  end)
end)
