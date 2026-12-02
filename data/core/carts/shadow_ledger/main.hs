-- Shadow Ledger - a stealth game for the KITE-32, written in KITE Haskell.
-- Magistrate Corvin Hale stole the city's debt ledger to rule the poor with it. Sable, a thief,
-- takes it back across six places: his gardens, his study, the docks, the customs house, the bank
-- hall and the vault. Guards walk their rounds; what they see in their light fills a meter.
--
-- Arrows: sneak.  B (held): run - fast, but loud.  A: knock out a guard from behind.
-- C: throw a coin (a noise somewhere else).  D: drop a smoke bomb.  START: pause.
--
-- The whole game is one pure value: appStep makes the next game from the last one and the
-- buttons, and appDraw turns a game into shapes. The KITE calls both 60 times a second, so the
-- costly part, what guards can see, only follows a few rays and reads the map from an array.
import Kite
import Data.Array

-- ---------------- the world ----------------
-- x, y (pixels, the middle), facing x, facing y, keys, coins, smoke bombs, steps walked,
-- noise made this frame (radius in pixels, 0 none), running (1) or sneaking (0)
data Thief = Thief Double Double Double Double Int Int Int Int Int Int

-- x, y, facing (radians), mode, suspicion (0-100), timer, path (tiles), round (tiles), next waypoint, spot (tile)
-- modes: 0 on rounds, 1 suspicious, 2 looking into it, 3 chasing, 4 searching, 5 going back,
--        6 knocked out, 7 knocked out and found
data Guard = Guard Double Double Double Int Int Int [(Int, Int)] [(Int, Int)] Int (Int, Int)

-- a thrown coin: x, y, speed x, speed y, frames left
data Coin = Coin Double Double Double Double Int

-- x, y, kind, frames left. Kinds: 0 smoke cloud, 1 noise ring, 2 "!" (seen), 3 a coin on the floor, 4 a pickup sparkle
data Fx = Fx Double Double Int Int

-- frames, detections, loot, loot in the level, takedowns, ledger page (0 or 1)
data Stats = Stats Int Int Int Int Int Int

-- phase (0 title, 1 briefing, 2 sneaking, 3 caught, 4 level done, 5 the end, 6 paused), level (0-5), map,
-- thief, guards, coins in flight, effects, stats, best (a rating 0-4 per level, as base-5 digits),
-- frame counter, message, message timer, sounds (frequency, hundredths, wave), rating of the last level
data Game = Game Int Int (Array Int Char) Thief [Guard] [Coin] [Fx] Stats Int Int String Int [(Int, Int, Int)] Int [([Int], [Int])]

mapW, mapH :: Int
mapW = 32
mapH = 18

idx :: Int -> Int -> Int
idx x y = y * mapW + x

-- ---------------- the six places ----------------
-- '#' wall  '.' lamplight  ',' shadow  'c' crate or cabinet  'w' water  'D' locked door  'k' key
-- '$' loot  'O' the page of the ledger (the Ledger itself on the last level)  'E' the way out  'S' start
levelMaps :: [[String]]
levelMaps =
  [ [ "################################"
    , "#S,,,,,,#,,,,,,,,,,,,,,,#,,,,,,#"
    , "#,,,,,,,#...............#,,O,,,#"
    , "#,,c,,,,#.......c.......#,,,,,,#"
    , "#,,,,,,,#...............#,,,,,,#"
    , "#,,,,,,,..........,,,,,,..,,,,,#"
    , "#,,,,,,,#.......,,,,,,,,#,,,,,,#"
    , "####,#########.######,######.###"
    , "#,,,,,,,,,#.....,,,,,,,,,,,#...#"
    , "#,,$,,,,,,#.....,,,,,,,,,,,#...#"
    , "#,,,,,,,,,......,,,ccc,,,,,....#"
    , "#,,,,,,,,,#.....,,,,,,,,,,,#...#"
    , "######.####.....,,,,,,,,,,,#...#"
    , "#,,,,,.,,,#.................,..#"
    , "#,,,,,.,,,#.....,,,,,,,,,,,#...#"
    , "#,,c,,.,,,#.....,,,,,,,,,,,#..E#"
    , "#,,,,,.,,,#.....,,,,$,,,,,,#...#"
    , "################################"
    ]
  , [ "################################"
    , "#S,,,,#,,,,,,,,,,,,,,,,,#,,,,,,#"
    , "#,,,,,#.................#,,k,,,#"
    , "#,,,,,#..c.........c....#,,,,,,#"
    , "#,,,,,..................#,,,,,,#"
    , "#,,,,,#.................#,,,,,,#"
    , "###.###..c.........c....####.###"
    , "#,,.,,#.................#,,,.,,#"
    , "#,,.,,#,,,,,,,,,,,,,,,,,#,,,.,,#"
    , "#,,..........,,,,,..........,$,#"
    , "#,,,,,#,,,,,,,,,,,,,,,,,#,,,,,,#"
    , "###D###########.#############.##"
    , "#,,,,,,,,,,#.....,,,#,,,,,,,,,,#"
    , "#,,O,,,,,,,#.....,,,#,,cc,,,,,,#"
    , "#,,,,,,,,,,#.....,,,.,,,,,,,,,,#"
    , "#,,$,,,,,,,#.....,,,#,,,,,,,,E,#"
    , "#,,,,,,,,,,#.....,,,#,,,,,,,,,,#"
    , "################################"
    ]
  , [ "################################"
    , "#S,,,,,cc,,,,,,,,,,,,,,,,cc,,,,#"
    , "#,,,,,,,,,......,,,,,......,,,,#"
    , "#,,c,,,,,,......,,,,,......,$,,#"
    , "#,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#"
    , "#,,,,c,,,,..............,,,,c,,#"
    , "#wwwwwwww,,....cc......,,wwwwww#"
    , "#wwwwwwww,,............,,wwwwww#"
    , "#wwwwwwww,,,,,,,,,,,,,,,,wwwwww#"
    , "#wwwwwwww....,,,,,,,,....wwwwww#"
    , "#wwwwwwww....,,,cc,,,....wwwwww#"
    , "#,,,,,,,,....,,,,,,,,....,,,,,,#"
    , "#,,c,,,,,......,,,.......,,c,,,#"
    , "#,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#"
    , "#,$,,,,,.........cc........,,,,#"
    , "#,,,,,,,..........,,.......,,O,#"
    , "#,,,,c,,,,,,,,,,,,,,,,,,,,,,,E,#"
    , "################################"
    ]
  , [ "################################"
    , "#S,,,,#......,,,,,,......#,,k,,#"
    , "#,,,,,#......,,,,,,......#,,,,,#"
    , "#,,,,,#..cc..,,,,,,..cc..D,,,,,#"
    , "#,,,,,.......,,,,,,......#,,,,,#"
    , "#,,,,,#......,,,,,,......#,,,,,#"
    , "#####.#####.######.#####.#######"
    , "#,,,,,,,,,#,,,,,,,,,,,,#,,,,,,,#"
    , "#,,k,,,,,,#,,cc,,,,,cc,#,,,$,,,#"
    , "#,,,,,,,,,..............,,,,,,,#"
    , "#,,,,,,,,,#,,,,,,,,,,,,#,,,,,,,#"
    , "####.######.###D####.########.##"
    , "#,,,.,,,,,,.,#,,,,,,#....,,,,,,#"
    , "#,,,.......,,#,,O,,,#....,,,c,,#"
    , "#,,,,,,,,,,,,#,,,,,,#.........,#"
    , "#,$,,,,c,,,,,#,,,,,,#....,,,,,,#"
    , "#,,,,,,,,,,,,#,,,,,,#....,,,,E,#"
    , "################################"
    ]
  , [ "################################"
    , "#S,,,#.......,,,,,,.......#,,,,#"
    , "#,,,,#.......,,,,,,.......#,k,,#"
    , "#,,,,#...c.............c..#,,,,#"
    , "#,,,,..........,,,,.......#,,,,#"
    , "#,,,,#...c.............c..#,,,,#"
    , "#,,,,#.......,,,,,,.......#,,$,#"
    , "##.######.#######.#####.#####.##"
    , "#,.,,,,,,.,,,,,,,.,,,,,.,,,,,,,#"
    , "#,..........................,,,#"
    , "#,,,,,,,,.,,,,,,,.,,,,,.,,,,,,,#"
    , "####.#######.####.#####.########"
    , "#,,,.,,,#.........,,,,....#,,,,#"
    , "#,,,.,,,#..c...........c..#,,,,#"
    , "#,$,.,,,#.........,,,,....D,,O,#"
    , "#,,,......................#,,,,#"
    , "#,,,,,,,#.........,,,,....#,,E,#"
    , "################################"
    ]
  , [ "################################"
    , "#S,,,,,,#,,,,,,,,,,,,,,#,,,,,,,#"
    , "#,,,,,,,#..............#,,,k,,,#"
    , "#,,c,,,,#..c........c..#,,,,,,,#"
    , "#,,,,,,,...............#,,,,,,,#"
    , "#,,,,,,,#..............#,,,,,,,#"
    , "#,,,,,,,#..c........c..#,,$,,,,#"
    , "####.#######.######.#######.####"
    , "#,,,.,,,,,,,.,,,,,,.,,,,,,,.,,,#"
    , "#,,,.......................,,,,#"
    , "#,,,,,,,,,,,.,,,,,,.,,,,,,,,,,,#"
    , "#############D##################"
    , "#,,,,,,,,,#,,,,,,,,,,,#,,,,,,,,#"
    , "#,,$,,,,,,#,,,,O,,,,,,#,,,,,,,,#"
    , "#,,,,,,,,,..,,,,,,,,,..,,,,,,,,#"
    , "#,,,,,,,,,#,,,,,,,,,,,#,,,,,,,,#"
    , "#,,,,,,,,,#,,,,,,,,,,,#,,,,,,,E#"
    , "################################"
    ]
  ]

-- each guard's round: the tiles it walks between, in order (it loops)
routes :: Int -> [[(Int, Int)]]
routes n = [ [ [(10, 2), (22, 2), (22, 5), (10, 5)], [(12, 13), (26, 13)] ]
           , [ [(8, 2), (22, 2), (22, 5), (8, 5)], [(3, 9), (27, 9)], [(12, 12), (16, 12), (16, 16), (12, 16)] ]
           , [ [(9, 2), (27, 2)], [(11, 7), (22, 7), (22, 11), (11, 11)], [(3, 13), (28, 13)] ]
           , [ [(7, 1), (24, 1), (24, 5), (7, 5)], [(2, 9), (29, 9)], [(21, 12), (26, 12), (26, 16), (21, 16)]
             , [(2, 13), (11, 13)] ]
           , [ [(6, 1), (25, 1), (25, 6), (6, 6)], [(12, 4), (19, 4)], [(2, 9), (27, 9)]
             , [(9, 12), (25, 12), (25, 16), (9, 16)], [(28, 12), (28, 16)] ]
           , [ [(9, 2), (22, 2), (22, 5), (9, 5)], [(1, 9), (30, 9)], [(11, 12), (21, 12), (21, 16), (11, 16)]
             , [(25, 1), (29, 1), (29, 6), (25, 6)], [(14, 15), (19, 15)], [(25, 12), (30, 12)] ]
           ] !! n

-- coins and smoke bombs you start with, seconds to beat for the time star, the look (0 mansion, 1 docks, 2 vault)
gadgets :: Int -> (Int, Int)
gadgets n = [(2, 1), (3, 1), (3, 1), (3, 2), (3, 2), (4, 2)] !! n

parTime :: Int -> Int
parTime n = [70, 100, 100, 130, 130, 160] !! n

theme :: Int -> Int
theme n = n `div` 2

-- ---------------- small helpers ----------------
sq :: Double -> Double
sq a = a * a

clampI :: Int -> Int -> Int -> Int
clampI lo hi v = max lo (min hi v)

tileAt :: Array Int Char -> Int -> Int -> Char
tileAt m x y = if x < 0 || y < 0 || x >= mapW || y >= mapH then '#' else m ! idx x y

cell :: Double -> Int
cell v = if v < 0 then -1 else truncate (v / 16)

at :: Array Int Char -> Double -> Double -> Char
at m x y = tileAt m (cell x) (cell y)

centre :: Int -> Double
centre t = fromIntegral (t * 16 + 8)

blocksWalk, blocksSight :: Char -> Bool
blocksWalk c = c == '#' || c == 'c' || c == 'w' || c == 'D'
blocksSight c = c == '#' || c == 'c' || c == 'D'

inSmoke :: [(Double, Double)] -> Double -> Double -> Bool
inSmoke clouds x y = any (\(sx, sy) -> sq (x - sx) + sq (y - sy) < 900) clouds

clouds :: [Fx] -> [(Double, Double)]
clouds fx = [ (x, y) | Fx x y k _ <- fx, k == 0 ]

-- nothing that blocks sight between two points (checked every 6 pixels)
clearSight :: Array Int Char -> [(Double, Double)] -> Double -> Double -> Double -> Double -> Bool
clearSight m cs x0 y0 x1 y1 = all open [1 .. n - 1]
  where
    d = sqrt (sq (x1 - x0) + sq (y1 - y0))
    n = max 1 (truncate (d / 6))
    open i = let f = fromIntegral i / fromIntegral n
                 x = x0 + (x1 - x0) * f
                 y = y0 + (y1 - y0) * f
             in not (blocksSight (at m x y)) && not (inSmoke cs x y)

-- an angle brought into -pi .. pi
wrap :: Double -> Double
wrap a = atan2 (sin a) (cos a)

turnTo :: Double -> Double -> Double -> Double
turnTo rate want a = if abs d <= rate then want else if d > 0 then a + rate else a - rate
  where d = wrap (want - a)

-- one step from (x, y) toward (tx, ty): new x, new y, arrived?
walkTo :: Double -> Double -> Double -> Double -> Double -> (Double, Double, Bool)
walkTo speed x y tx ty
  | d <= speed = (tx, ty, True)
  | otherwise = (x + (tx - x) / d * speed, y + (ty - y) / d * speed, False)
  where d = sqrt (sq (tx - x) + sq (ty - y))

-- the shortest walk on the map from one tile to another (not counting the first), up to 60 steps
unvisited :: Array Int Int
unvisited = listArray (0, mapW * mapH - 1) (replicate (mapW * mapH) (-1))

findPath :: Array Int Char -> (Int, Int) -> (Int, Int) -> [(Int, Int)]
findPath m (sx, sy) (gx, gy)
  | start == goal || blocksWalk (tileAt m gx gy) = []
  | otherwise = go [start] (unvisited // [(start, start)]) 0
  where
    start = idx sx sy
    goal = idx gx gy
    go frontier prev d
      | null frontier || d > 60 = []
      | marks ! goal >= 0 = back marks goal []
      | otherwise = go fresh2 marks (d + 1)
      where
        fresh = [ (j, i) | i <- frontier, j <- [i + 1, i - 1, i + mapW, i - mapW]
                         , prev ! j < 0, not (blocksWalk (m ! j)) ]
        marks = prev // fresh -- the last parent written wins, so each tile is kept once
        fresh2 = [ j | (j, i) <- fresh, marks ! j == i ]
    back prev j acc = if j == start then acc else back prev (prev ! j) ((j `mod` mapW, j `div` mapW) : acc)

-- ---------------- starting ----------------
appStart :: Int -> Game
appStart best = Game 0 (min 5 (opened best)) blank (Thief 0 0 1 0 0 0 0 0 0 0) [] [] [] (Stats 0 0 0 0 0 0) best 0 "" 0 [] 0 []

blank :: Array Int Char
blank = listArray (0, 0) "#"

appBest :: Game -> Int
appBest (Game _ _ _ _ _ _ _ _ best _ _ _ _ _ _) = best

-- the rating (0-4) saved for a level, and how many levels are open
ratingOf :: Int -> Int -> Int
ratingOf best n = (best `div` (5 ^ n)) `mod` 5

opened :: Int -> Int
opened best = length (takeWhile (\n -> ratingOf best n > 0) [0 .. 5])

loadLevel :: Int -> Game -> Game
loadLevel n (Game _ _ _ _ _ _ _ _ best t _ _ _ r _) =
  Game 2 n m (Thief (centre sx) (centre sy) 1 0 0 coins smokes 0 0 0) guards [] [] (Stats 0 0 0 loot 0 0)
       best t "goal" 180 [(330, 20, 3)] r (tileRows n m)
  where
    rows = levelMaps !! n
    m = listArray (0, mapW * mapH - 1) (map (\c -> if c == 'S' then ',' else c) (concat rows))
    (sx, sy) = head [ (x, y) | (y, row) <- zip [0 ..] rows, (x, c) <- zip [0 ..] row, c == 'S' ]
    loot = length (filter (== '$') (concat rows))
    (coins, smokes) = gadgets n
    guards = [ Guard (centre x) (centre y) (facing r0) 0 0 0 [] r0 1 (x, y) | r0@((x, y) : _) <- routes n ]
    facing ((x0, y0) : (x1, y1) : _) = atan2 (fromIntegral (y1 - y0)) (fromIntegral (x1 - x0))
    facing _ = 0

-- ---------------- the loop ----------------
appStep :: Pad -> Game -> Game
appStep p g = advance p (tick g)

tick :: Game -> Game
tick (Game ph n m th gs cs fx st best t msg mt _ r rw) =
  Game ph n m th gs cs (filter (\(Fx _ _ _ f) -> f > 0) (map age fx)) st best (t + 1) msg (max 0 (mt - 1)) [] r rw
  where age (Fx x y k f) = Fx x y k (if ph == 2 then f - 1 else f)

advance :: Pad -> Game -> Game
advance p g@(Game ph n m th gs cs fx st best t msg mt snd r rw)
  | ph == 0 = titleKeys p g
  | ph == 1 = if go then loadLevel n g else g
  | ph == 2 = if pressed bStart p then Game 6 n m th gs cs fx st best t msg mt snd r rw else play p g
  | ph == 3 = if go then loadLevel n g else if pressed bB p then appStart best else g
  | ph == 4 = if go then (if n == 5 then Game 5 n m th gs cs fx st best t msg 90 snd r rw else Game 1 (n + 1) m th gs cs fx st best t msg mt snd r rw) else g
  | ph == 5 = if go && mt == 0 then appStart best else g
  | otherwise = if pressed bStart p || pressed bA p then Game 2 n m th gs cs fx st best t msg mt snd r rw
                else if pressed bB p then appStart best else g
  where go = pressed bA p || pressed bStart p

titleKeys :: Pad -> Game -> Game
titleKeys p (Game ph n m th gs cs fx st best t msg mt snd r rw)
  | pressed bA p || pressed bStart p = Game 1 n m th gs cs fx st best t msg mt [(520, 8, 1)] r rw
  | pressed bLeft p || pressed bUp p = Game ph (max 0 (n - 1)) m th gs cs fx st best t msg mt [(400, 4, 1)] r rw
  | pressed bRight p || pressed bDown p = Game ph (min top (n + 1)) m th gs cs fx st best t msg mt [(400, 4, 1)] r rw
  | otherwise = Game ph n m th gs cs fx st best t msg mt snd r rw
  where top = min 5 (opened best)

-- one frame of sneaking
play :: Pad -> Game -> Game
play p g = guardsAct (flyCoins (useGadgets p (moveThief p (count g))))

count :: Game -> Game
count (Game ph n m th gs cs fx (Stats f d l lt k pg) best t msg mt snd r rw) =
  Game ph n m th gs cs fx (Stats (f + 1) d l lt k pg) best t msg mt snd r rw

say :: String -> Game -> Game
say key (Game ph n m th gs cs fx st best t _ _ snd r rw) = Game ph n m th gs cs fx st best t key 150 snd r rw

sound :: Int -> Int -> Int -> Game -> Game
sound f l w (Game ph n m th gs cs fx st best t msg mt snd r rw) = Game ph n m th gs cs fx st best t msg mt ((f, l, w) : snd) r rw

-- ---------------- the thief ----------------
moveThief :: Pad -> Game -> Game
moveThief p g@(Game ph n m (Thief x y fx fy keys coins smokes steps _ _) gs cs fxs st best t msg mt snd r rw) =
  pickUp (Game ph n m2 (Thief x2 y2 fx2 fy2 keys2 coins smokes steps2 noise run) gs cs fxs st best t msg mt snd2 r rw2)
  where
    dx = (if held bRight p then 1 else 0) - (if held bLeft p then 1 else 0) :: Int
    dy = (if held bDown p then 1 else 0) - (if held bUp p then 1 else 0) :: Int
    moving = dx /= 0 || dy /= 0
    run = if moving && held bB p then 1 else 0
    speed = (if run == 1 then 1.8 else 1.2) * (if dx /= 0 && dy /= 0 then 0.7071 else 1.0)
    -- a locked door you walk into opens if you carry a key
    want = [ (cell (x + fromIntegral dx * 7 + ox), cell (y + fromIntegral dy * 7 + oy)) | (ox, oy) <- [(-4, -4), (4, -4), (-4, 4), (4, 4)] ]
    doors = dedupe [ (a, b) | (a, b) <- want, tileAt m a b == 'D' ]
    opening = if keys > 0 && moving then take 1 doors else []
    m2 = if null opening then m else m // [ (idx a b, '.') | (a, b) <- opening ]
    rw2 = if null opening then rw else tileRows n m2
    keys2 = keys - length opening
    snd2 = if null opening then snd else (660, 12, 1) : (440, 12, 1) : snd
    nx = x + fromIntegral dx * speed
    x2 = if free m2 nx y then nx else x
    ny = y + fromIntegral dy * speed
    y2 = if free m2 x2 ny then ny else y
    fx2 = if moving then fromIntegral dx else fx
    fy2 = if moving then fromIntegral dy else fy
    steps2 = if moving then steps + 1 else steps
    noise = if run == 1 then 72 else 0

dedupe :: [(Int, Int)] -> [(Int, Int)]
dedupe [] = []
dedupe (q : qs) = q : dedupe (filter (/= q) qs)

-- the thief's body (a 10 x 10 box) fits there
free :: Array Int Char -> Double -> Double -> Bool
free m x y = all (\(ox, oy) -> not (blocksWalk (at m (x + ox) (y + oy)))) [(-5, -5), (5, -5), (-5, 5), (5, 5)]

pickUp :: Game -> Game
pickUp g@(Game ph n m th@(Thief x y fx fy keys coins smokes steps noise run) gs cs fxs st@(Stats f d l lt k pg) best t msg mt snd r rw)
  | c == 'k' = say "got_key" (taken (Thief x y fx fy (keys + 1) coins smokes steps noise run) st [(880, 8, 1), (1320, 10, 1)])
  | c == '$' = say "got_loot" (taken th (Stats f d (l + 1) lt k pg) [(990, 6, 0), (1480, 10, 0)])
  | c == 'O' = say (if n == 5 then "got_ledger" else "got_page") (taken th (Stats f d l lt k 1) [(520, 10, 3), (780, 10, 3), (1040, 20, 3)])
  | c == 'E' && pg == 1 = levelDone g
  | c == 'E' && mt == 0 = say "need_page" g
  | otherwise = g
  where
    tx = cell x
    ty = cell y
    c = tileAt m tx ty
    m2 = m // [(idx tx ty, '.')]
    taken th2 st2 tones = Game ph n m2 th2 gs cs (Fx x y 4 30 : fxs) st2 best t msg mt (tones ++ snd) r (tileRows n m2)

-- ---------------- gadgets and takedowns ----------------
useGadgets :: Pad -> Game -> Game
useGadgets p g@(Game ph n m th@(Thief x y fx fy keys coins smokes steps noise run) gs cs fxs st@(Stats f d l lt k pg) best t msg mt snd r rw)
  | pressed bA p && not (null targets) =
      say "takedown" (Game ph n m th (map knock gs) cs fxs (Stats f d l lt (k + 1) pg) best t msg mt ((110, 12, 4) : (160, 10, 3) : snd) r rw)
  | pressed bC p && coins > 0 =
      Game ph n m (Thief x y fx fy keys (coins - 1) smokes steps noise run) gs (Coin x y (fx * 3.2) (fy * 3.2) 24 : cs) fxs st best t msg mt ((1200, 4, 1) : snd) r rw
  | pressed bD p && smokes > 0 =
      Game ph n m (Thief x y fx fy keys coins (smokes - 1) steps noise run) gs cs (Fx x y 0 300 : fxs) st best t msg mt ((90, 40, 4) : snd) r rw
  | otherwise = g
  where
    targets = filter behind gs
    -- close, not chasing you, and facing away from you
    behind (Guard gx gy a mode _ _ _ _ _ _) =
      mode /= 3 && mode < 6 && sq (x - gx) + sq (y - gy) < 400 && (x - gx) * cos a + (y - gy) * sin a < 0
    first = head targets
    knock gd@(Guard gx gy a _ _ _ _ rt wp sp) = if same gd first then Guard gx gy a 6 0 0 [] rt wp sp else gd
    same (Guard ax ay _ _ _ _ _ _ _ _) (Guard bx by _ _ _ _ _ _ _ _) = ax == bx && ay == by

-- coins fly until they hit something or slow down, then make a noise where they land
flyCoins :: Game -> Game
flyCoins (Game ph n m th gs cs fxs st best t msg mt snd r rw) =
  Game ph n m th gs flying (landed ++ fxs) st best t msg mt (if null landed then snd else (1500, 5, 1) : (1100, 5, 1) : snd) r rw
  where
    moved = [ step c | c <- cs ]
    step (Coin x y vx vy f) = if blocksSight (at m (x + vx) (y + vy)) || f <= 1 then Coin x y 0 0 0 else Coin (x + vx) (y + vy) vx vy (f - 1)
    flying = [ c | c@(Coin _ _ _ _ f) <- moved, f > 0 ]
    landed = concat [ [Fx x y 1 40, Fx x y 3 240] | Coin x y _ _ f <- moved, f == 0 ]

-- ---------------- the guards ----------------
guardsAct :: Game -> Game
guardsAct (Game ph n m th@(Thief tx ty _ _ _ _ _ _ noise run) gs cs fxs (Stats f d l lt k pg) best t msg mt snd r rw) =
  Game ph2 n m th gs3 cs (alarms ++ fxs) (Stats f (d + found) l lt k pg) best t msg mt snd2 r rw
  where
    cl = clouds fxs
    noises = [ (tx, ty, fromIntegral noise) | noise > 0 ] ++ [ (x, y, 120) | Fx x y kind life <- fxs, kind == 1, life == 40 ]
    results = map (guardStep m cl th noises (t `mod` 15 == 0)) gs
    gs2 = [ g2 | (g2, _, _) <- results ]
    found = sum [ a | (_, a, _) <- results ]
    caught = any (\(_, _, c) -> c) results
    gs3 = spotBodies m cl gs2
    alarms = [ Fx gx (gy - 20) 2 40 | ((Guard gx gy _ _ _ _ _ _ _ _), a, _) <- results, a > 0 ]
    ph2 = if caught then 3 else ph
    snd2 = (if found > 0 then [(880, 15, 1), (660, 25, 1)] else []) ++ (if caught then [(200, 60, 2), (150, 60, 2)] else []) ++ snd

-- how fast a guard grows suspicious of what it sees (0: it does not see you)
notice :: Array Int Char -> [(Double, Double)] -> Thief -> Guard -> Int
notice m cs (Thief tx ty _ _ _ _ _ _ _ run) (Guard gx gy a _ _ _ _ _ _ _)
  | d > reach || d < 0.5 = 0
  | vx * cos a + vy * sin a < 0.77 * d = 0 -- outside the cone (40 degrees each side)
  | inSmoke cs tx ty || not (clearSight m cs gx gy tx ty) = 0
  | otherwise = (if dark then 2 else if d < 48 then 6 else 3) * (if run == 1 then 2 else 1)
  where
    vx = tx - gx
    vy = ty - gy
    d = sqrt (sq vx + sq vy)
    dark = at m tx ty == ','
    reach = if dark then 28 else 100

-- one guard, one frame: the new guard, 1 if it just spotted you, and whether it caught you
guardStep :: Array Int Char -> [(Double, Double)] -> Thief -> [(Double, Double, Double)] -> Bool -> Guard -> (Guard, Int, Bool)
guardStep m cs th@(Thief tx ty _ _ _ _ _ _ _ _) noises refresh g@(Guard x y a mode susp timer path rt wp spot)
  | mode >= 6 = (g, 0, False)
  | mode == 3 = chase
  | gain > 0 && susp + gain >= 100 = (Guard x y (face tx ty) 3 100 0 (findPath m here you) rt wp you, 1, False)
  | gain > 0 && mode /= 2 && susp + gain >= 30 = (Guard x y (turnTo 0.15 (face tx ty) a) 1 (susp + gain) 50 [] rt wp you, 0, False)
  | gain > 0 = (moveOn m (Guard x y a mode (susp + gain) timer path rt wp spot), 0, False)
  | not (null heard) && mode /= 2 = (Guard x y a 1 (max susp 35) 30 [] rt wp (head heard), 0, False)
  | not (null heard) = (Guard x y a 2 susp timer (findPath m here (head heard)) rt wp (head heard), 0, False)
  | otherwise = (moveOn m (Guard x y a mode (if mode == 0 || mode == 5 then max 0 (susp - 1) else susp) timer path rt wp spot), 0, False)
  where
    gain = notice m cs th g
    here = (cell x, cell y)
    you = (cell tx, cell ty)
    face px py = atan2 (py - y) (px - x)
    heard = [ (cell nx, cell ny) | (nx, ny, rad) <- noises, sq (nx - x) + sq (ny - y) < sq rad ]
    chase
      | sq (tx - x) + sq (ty - y) < 121 = (g, 0, True)
      | gain > 0 =
          let path2 = if refresh || null path || you /= spot then findPath m here you else path
              (x2, y2, a2, path3) = follow 1.45 x y a path2
              (x3, y3) = if null path3 then (x2 + (tx - x2) / dist * 1.45, y2 + (ty - y2) / dist * 1.45) else (x2, y2)
              dist = max 1 (sqrt (sq (tx - x2) + sq (ty - y2)))
          in (Guard x3 y3 (if null path3 then face tx ty else a2) 3 100 0 path3 rt wp you, 0, False)
      | timer > 150 || null path = (Guard x y a 4 60 150 [] rt wp spot, 0, False)
      | otherwise = let (x2, y2, a2, path2) = follow 1.45 x y a path
                    in (Guard x2 y2 a2 3 100 (timer + 1) path2 rt wp spot, 0, False)

-- a guard going about its business when nothing new happens
moveOn :: Array Int Char -> Guard -> Guard
moveOn m0 (Guard x y a mode susp timer path rt wp spot)
  | mode == 0 && timer > 0 = Guard x y (turnTo 0.05 (aim (rt !! wp)) a) 0 susp (timer - 1) path rt wp spot
  | mode == 0 = let (tx, ty) = rt !! wp
                    (x2, y2, arrived) = walkTo 0.6 x y (centre tx) (centre ty)
                    a2 = if arrived then a else turnTo 0.2 (atan2 (centre ty - y) (centre tx - x)) a
                in Guard x2 y2 a2 0 susp (if arrived then 45 else 0) path rt (if arrived then (wp + 1) `mod` length rt else wp) spot
  | mode == 1 = if timer > 0 then Guard x y (turnTo 0.12 (aim spot) a) 1 susp (timer - 1) path rt wp spot
                else Guard x y a 2 susp 0 (findPath m0 (cell x, cell y) spot) rt wp spot
  | mode == 2 = if null path then Guard x y a 4 susp 120 [] rt wp spot
                else let (x2, y2, a2, p2) = follow 0.9 x y a path in Guard x2 y2 a2 2 susp timer p2 rt wp spot
  | mode == 4 = if timer > 0 then Guard x y (a + 0.035) 4 (max 0 (susp - 1)) (timer - 1) path rt wp spot
                else Guard x y a 5 susp 0 (findPath m0 (cell x, cell y) (rt !! wp)) rt wp spot
  | null path = Guard x y a 0 susp 0 [] rt wp spot
  | otherwise = let (x2, y2, a2, p2) = follow 0.7 x y a path in Guard x2 y2 a2 5 susp timer p2 rt wp spot
  where
    aim (px, py) = atan2 (centre py - y) (centre px - x)

-- walking a path of tiles: new x, y, facing and the rest of the path
follow :: Double -> Double -> Double -> Double -> [(Int, Int)] -> (Double, Double, Double, [(Int, Int)])
follow _ x y a [] = (x, y, a, [])
follow speed x y a ((px, py) : rest) = (x2, y2, turnTo 0.25 (atan2 (centre py - y) (centre px - x)) a, if arrived then rest else (px, py) : rest)
  where (x2, y2, arrived) = walkTo speed x y (centre px) (centre py)

-- guards who see a knocked-out guard come to look (each one is only found once)
spotBodies :: Array Int Char -> [(Double, Double)] -> [Guard] -> [Guard]
spotBodies m cs gs
  | null bodies = gs
  | otherwise = map check gs
  where
    bodies = [ (bx, by) | Guard bx by _ mode _ _ _ _ _ _ <- gs, mode == 6 ]
    seen = [ (bx, by) | (bx, by) <- bodies, any (sees bx by) gs ]
    sees bx by (Guard gx gy a mode _ _ _ _ _ _) =
      (mode == 0 || mode == 5) && sq (bx - gx) + sq (by - gy) < 8100 && (bx - gx) * cos a + (by - gy) * sin a > 0.77 * sqrt (sq (bx - gx) + sq (by - gy))
      && clearSight m cs gx gy bx by
    check g@(Guard gx gy a mode susp timer path rt wp spot)
      | mode == 6 && (gx, gy) `elem` seen = Guard gx gy a 7 0 0 [] rt wp spot
      | (mode == 0 || mode == 5) && any (\(bx, by) -> sees bx by g) seen =
          let (bx, by) = head [ b | b@(bx', by') <- seen, sees bx' by' g ] in Guard gx gy a 1 (max susp 50) 40 [] rt wp (cell bx, cell by)
      | otherwise = g

-- ---------------- the end of a level ----------------
-- one star for getting out, one for never being spotted, one for all the loot, one for the time
levelDone :: Game -> Game
levelDone (Game _ n m th gs cs fxs st@(Stats f d l lt _ _) best t msg mt snd _ rw) =
  Game 4 n m th gs cs fxs st best2 t msg mt ((523, 15, 3) : (659, 15, 3) : (784, 30, 3) : snd) rating rw
  where
    rating = 1 + (if d == 0 then 1 else 0) + (if l == lt then 1 else 0) + (if f <= parTime n * 60 then 1 else 0)
    old = ratingOf best n
    best2 = if rating > old then best + (rating - old) * 5 ^ n else best

-- ---------------- drawing ----------------
appDraw :: Game -> [Shape]
appDraw g@(Game ph _ _ _ _ _ _ _ _ _ _ _ snd _ _)
  | ph == 0 = title g ++ tones
  | ph == 1 = briefing g ++ tones
  | ph == 5 = ending g ++ tones
  | otherwise = world g ++ hud g ++ overlay ++ tones
  where
    tones = map (\(f, l, w) -> Tone f l w) snd
    overlay
      | ph == 3 = [ Box 40 52 240 58 0, Frame 40 52 240 58 8, Label "caught" "" 52 60 8, Label "caught2" "" 52 76 7
                  , Label "caught3" "" 52 92 6 ]
      | ph == 4 = doneBox g
      | ph == 6 = [ Box 60 60 200 44 0, Frame 60 60 200 44 13, Label "paused" "" 72 68 10, Label "pause2" "" 72 86 6 ]
      | otherwise = []

camera :: Thief -> (Int, Int)
camera (Thief x y _ _ _ _ _ _ _ _) = (clampI 0 (mapW * 16 - 320) (truncate x - 160), clampI 0 (mapH * 16 - 164) (truncate y - 82))

-- the sprites of every map row, made once per level and again when a door opens or something is taken:
-- the floor or wall of each place, and what lies on it (-1: nothing). Strip draws a whole row at once.
tileRows :: Int -> Array Int Char -> [([Int], [Int])]
tileRows n m = [ ([ ground (m ! idx a b) a | a <- [0 .. mapW - 1] ], things b) | b <- [0 .. mapH - 1] ]
  where
    base = [0, 16, 24] !! theme n
    ground c a
      | c == '#' = base + 2
      | c == ',' = base + 1
      | c == 'c' = base + 3
      | c == 'w' = 20 + a `mod` 2
      | c == 'D' = 4
      | c == 'E' = 15
      | otherwise = base
    -- a row with nothing on it is empty, so drawing it costs nothing
    things b = let row = [ thing (m ! idx a b) | a <- [0 .. mapW - 1] ] in if all (< 0) row then [] else row
    thing c
      | c == 'k' = 5
      | c == '$' = 6
      | c == 'O' = if n == 5 then 23 else 7
      | otherwise = -1

world :: Game -> [Shape]
world (Game _ n m th@(Thief x y fx _ _ _ _ steps _ run) gs cs fxs _ _ t _ _ _ _ rw) =
  tiles ++ concatMap effect (filter (\(Fx _ _ k _) -> k == 3) fxs) ++ concatMap cone gs ++ concatMap guard gs
  ++ [ (if fx < 0 then Flip else Sprite) body (sx x - 8) (sy y - 8) ]
  ++ (if run == 1 then [Ring (sx x) (sy y) (20 + (t `mod` 10) * 5) 5] else [])
  ++ [ Circle (sx cx') (sy cy') 2 10 | Coin cx' cy' _ _ _ <- cs ]
  ++ concatMap effect (filter (\(Fx _ _ k _) -> k /= 3) fxs)
  where
    (camX, camY) = camera th
    sx v = truncate v - camX
    sy v = truncate v - camY + 16
    ty0 = camY `div` 16
    shown = [ (b * 16 - camY + 16, row) | (b, row) <- zip [0 ..] rw, b >= ty0, b <= ty0 + 10 ]
    tiles = [ Strip ground (negate camX) y | (y, (ground, _)) <- shown ] ++ [ Strip things (negate camX) y | (y, (_, things)) <- shown ]
    cl = clouds fxs
    body = (if at m x y == ',' then 10 else 8) + (steps `div` 8) `mod` 2
    onScreen gx gy = sx gx > -110 && sx gx < 430 && sy gy > -110 && sy gy < 290
    cone (Guard gx gy a mode susp _ _ _ _ _)
      | mode >= 6 || not (onScreen gx gy) = []
      | otherwise = [ Line (sx gx) (sy gy) (sx ex) (sy ey) dim | (k, (ex, ey)) <- zip [0 ..] ends, odd (k :: Int) ]
                    ++ zipWith (\(x1, y1) (x2, y2) -> Line (sx x1) (sy y1) (sx x2) (sy y2) rim) ends (tail ends)
      where
        ends = [ reach (a + fromIntegral k * 0.233) | k <- [-3 .. 3 :: Int] ]
        reach b = go 12
          where c = cos b
                sn = sin b
                go d = let px = gx + c * d
                           py = gy + sn * d
                       in if d >= 96 || blocksSight (at m px py) || (not (null cl) && inSmoke cl px py)
                          then (gx + c * (d - 6), gy + sn * (d - 6)) else go (d + 12)
        (dim, rim) = if mode == 3 then (24, 8) else if mode == 0 && susp == 0 then (55, 57) else (25, 9)
    guard (Guard gx gy a mode susp _ _ _ _ _)
      | mode >= 6 = [ Sprite 14 (sx gx - 8) (sy gy - 8), Text "z" (sx gx + 4) (sy gy - 12 - (t `div` 12) `mod` 4) 12 ]
      | otherwise = [ (if cos a < 0 then Flip else Sprite) (12 + (t `div` 12) `mod` 2) (sx gx - 8) (sy gy - 8) ]
                    ++ (if susp > 0 then [ Box (sx gx - 7) (sy gy - 13) 14 3 0
                                         , Box (sx gx - 7) (sy gy - 13) (max 1 (susp * 14 `div` 100)) 3 (if mode == 3 then 8 else if susp >= 30 then 9 else 10) ] else [])
                    ++ (if mode == 3 then [Text "!" (sx gx - 2) (sy gy - 23) 8]
                        else if mode == 1 || mode == 2 || mode == 4 then [Text "?" (sx gx - 3) (sy gy - 23) 10] else [])
    effect (Fx ex ey kind life)
      | kind == 0 = [ Circle (sx ex + ox) (sy ey + oy) (rad + (t `div` 9 + ox) `mod` 3) col
                    | (ox, oy, col) <- [(-12, -6, 13), (10, -8, 13), (-8, 9, 13), (9, 8, 13), (0, 0, 6), (-4, -3, 7)] ]
      | kind == 1 = [ Ring (sx ex) (sy ey) ((40 - life) * 3) 7 ]
      | kind == 2 = [ Text "!" (sx ex - 2) (sy ey - (40 - life) `div` 4) 8 ]
      | kind == 3 = [ Circle (sx ex) (sy ey) 2 10, Point (sx ex) (sy ey - 1) 7 ]
      | otherwise = [ Ring (sx ex) (sy ey) ((30 - life) `div` 2 + 2) 10 ]
      where rad = if life < 60 then 4 + life `div` 10 else 12

clock :: Int -> String
clock frames = show (s `div` 60) ++ ":" ++ (if s `mod` 60 < 10 then "0" else "") ++ show (s `mod` 60)
  where s = frames `div` 60

hud :: Game -> [Shape]
hud (Game _ n m (Thief x y _ _ keys coins smokes _ _ _) _ _ _ (Stats f d l lt _ pg) _ t msg mt _ _ _) =
  [ Box 0 0 320 16 0, Line 0 15 319 15 5, Label ("lvl" ++ show n) "" 4 4 7
  , Sprite 5 108 0, Text (show keys) 124 4 7, Sprite 22 140 0, Text (show coins) 156 4 7
  , Sprite 32 172 0, Text (show smokes) 188 4 7, Sprite 6 204 0, Text (show l ++ "/" ++ show lt) 220 4 7
  , Sprite (if pg == 1 then (if n == 5 then 23 else 7) else 33) 246 0
  , Sprite (if at m x y == ',' then 31 else 30) 262 0
  , Text (clock f) 282 4 (if f > parTime n * 60 then 6 else 7) ]
  ++ (if d > 0 then [Box 290 152 30 12 0, Text ("!" ++ show d) 294 154 8] else [])
  ++ (if mt > 0 then [Box 0 166 320 14 0, Line 0 166 319 166 5, Label msg "" 6 169 7] else [])

stars :: Int -> String
stars r = replicate r '*' ++ replicate (4 - r) '.'

doneBox :: Game -> [Shape]
doneBox (Game _ n _ _ _ _ _ (Stats f d l lt k _) best _ _ _ _ r _) =
  [ Box 30 26 260 128 0, Frame 30 26 260 128 10, Label (if n == 5 then "done_last" else "done") "" 42 32 10
  , Label "r_time" (" " ++ clock f ++ "  (" ++ clock (parTime n * 60) ++ ")") 42 50 (if f <= parTime n * 60 then 11 else 7)
  , Label "r_seen" (" " ++ show d) 42 62 (if d == 0 then 11 else 8)
  , Label "r_loot" (" " ++ show l ++ "/" ++ show lt) 42 74 (if l == lt then 11 else 7)
  , Label "r_takedowns" (" " ++ show k) 42 86 7
  , Label ("rank" ++ show r) "" 42 104 10, Text (stars r) 200 104 10
  , Label "r_best" (" " ++ stars (ratingOf best n)) 42 118 6
  , Label "press" "" 42 136 13 ]

title :: Game -> [Shape]
title (Game _ n _ _ _ _ _ _ best t _ _ _ _ _) =
  [ Fill 0 ] ++ [ Sprite 2 (x * 16) 0 | x <- [0 .. 19] ] ++ [ Sprite 2 (x * 16) 164 | x <- [0 .. 19] ]
  ++ [ Big 40 144 20 2, Label "title" "" 112 56 10, Label "tagline" "" 20 70 7 ]
  ++ concat [ row i | i <- [0 .. 5] ]
  ++ [ Label "keys1" "" 20 152 6 ]
  ++ (if (t `div` 30) `mod` 2 == 0 then [Label "press" "" 200 140 10] else [])
  where
    top = min 5 (opened best)
    row i = let y = 84 + i * 9
                open = i <= top
            in (if i == n then [Box 16 (y - 1) 180 9 1, Text ">" 18 y 10] else [])
               ++ [ Label ("lvl" ++ show i) "" 28 y (if open then 7 else 5)
                  , Text (if open then stars (ratingOf best i) else "") 150 y 10 ]
               ++ (if open then [] else [Label "locked" "" 150 y 5])

briefing :: Game -> [Shape]
briefing (Game _ n _ _ _ _ _ _ best t _ _ _ _ _) =
  [ Fill 0, Box 0 0 320 20 17, Label ("lvl" ++ show n) "" 12 6 10, Label "chapter" (" " ++ show (n + 1) ++ "/6") 240 6 6 ]
  ++ [ Label ("story" ++ show n ++ "_" ++ show i) "" 16 (32 + i * 12) 7 | i <- [0 .. 4] ]
  ++ [ Label ("hint" ++ show n) "" 16 104 11, Label "hint_keys" "" 16 120 6, Label "hint_keys2" "" 16 132 6 ]
  ++ [ Sprite (if n == 5 then 23 else 7) 288 150 ]
  ++ (if (t `div` 30) `mod` 2 == 0 then [Label "press" "" 16 160 10] else [])
  ++ (if ratingOf best n > 0 then [Label "r_best" (" " ++ stars (ratingOf best n)) 160 160 6] else [])

ending :: Game -> [Shape]
ending (Game _ _ _ _ _ _ _ _ best _ _ mt _ _ _) =
  [ Fill 0, Big 40 144 16 2 ]
  ++ [ Label ("end" ++ show i) "" 16 (56 + i * 12) 7 | i <- [0 .. 5] ]
  ++ [ Label "end_stars" (" " ++ show (sum [ ratingOf best i | i <- [0 .. 5] ]) ++ "/24") 16 136 10 ]
  ++ (if mt == 0 then [Label "end_press" "" 16 156 13] else [])
