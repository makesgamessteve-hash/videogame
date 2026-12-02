-- Iron Mercs - a squad tactics game for the KITE-32, written in KITE Haskell.
-- Lead four mercenaries through four missions, one turn at a time. Every
-- soldier has 4 action points: a step costs 1, a shot costs 2. Walls stop
-- bullets, crates and sandbags give cover.
--
-- Arrows (or the mouse): move the cursor.  A: pick a merc, walk, or shoot.
-- B: let go of the merc.  D or START: end your turn.
--
-- The whole game is one pure value: appStep makes the next game from the
-- last one and the buttons, and appDraw turns a game into shapes.
import Kite

-- x, y, hit points, action points, kind (0-3 mercs, 4 rifleman, 5 sniper, 6 commander), number
data Unit = Unit Int Int Int Int Int Int

-- an effect: x, y, sprite, frames left
data Fx = Fx Int Int Int Int

-- phase (0 title, 1 briefing, 2 your turn, 3 their turn, 4 mission won, 5 squad lost, 6 all won),
-- mission, map, units, cursor x, cursor y, picked unit (-1 none; on their turn: who acts),
-- random seed, timer, effects, message, missions won, places the picked merc can walk to
data Game = Game Int Int [String] [Unit] Int Int Int Int Int [Fx] String Int [(Int, Int)]

maps :: [[String]]
maps =
  [ [ "####################"
    , "#..1.....,,,......r#"
    , "#.2...c...,,..s....#"
    , "#..3......,,..s..r.#"
    , "#.4....####.......,#"
    , "#......#..c...,,...#"
    , "#..s...#......,,.r.#"
    , "#..s......c........#"
    , "#.........#........#"
    , "####################" ]
  , [ "####################"
    , "#1....~~~~~....,,.n#"
    , "#2....~~~~~..c.....#"
    , "#.....~~~~~....s.r.#"
    , "#3..c.........,s...#"
    , "#4....#####........#"
    , "#.....#,,.#..c..r..#"
    , "#..s......#........#"
    , "#..s......c.....n..#"
    , "####################" ]
  , [ "####################"
    , "#12....#....r.#....#"
    , "#34.c..#......#.n..#"
    , "#......###.##..#...#"
    , "#..s.......,,......#"
    , "#..s..c....,,..c.r.#"
    , "#######.###....#####"
    , "#.....,,....s....r.#"
    , "#..c.......cs..n...#"
    , "####################" ]
  , [ "####################"
    , "#1.....xx.....s..r.#"
    , "#2..c..xx..c..s....#"
    , "#.......#####......#"
    , "#3..s...#.C.#..n...#"
    , "#4..s...#...#......#"
    , "#.......##.##..c.r.#"
    , "#..c..........,,...#"
    , "#.....r...c...,,..n#"
    , "####################" ]
  ]

-- ---------------- small helpers ----------------
ux, uy, uhp, uap, ukind, unum :: Unit -> Int
ux (Unit x _ _ _ _ _) = x
uy (Unit _ y _ _ _ _) = y
uhp (Unit _ _ h _ _ _) = h
uap (Unit _ _ _ a _ _) = a
ukind (Unit _ _ _ _ k _) = k
unum (Unit _ _ _ _ _ n) = n

mine :: Unit -> Bool
mine u = ukind u < 4

alive :: Unit -> Bool
alive u = uhp u > 0

tileAt :: [String] -> Int -> Int -> Char
tileAt rows x y
  | x < 0 || y < 0 || y >= length rows || x >= 20 = '#'
  | otherwise = (rows !! y) !! x

blocksMove :: Char -> Bool
blocksMove c = c == '#' || c == 'c' || c == 's' || c == '~'

unitAt :: [Unit] -> Int -> Int -> [Unit]
unitAt us x y = filter (\u -> alive u && ux u == x && uy u == y) us

-- random numbers from a seed: (number below n, next seed)
rand :: Int -> Int -> (Int, Int)
rand seed n = (((next `div` 65536) `mod` n), next)
  where next = (seed * 1103515245 + 12345) `mod` 2147483648

-- ---------------- building a mission ----------------
startUnits :: [String] -> [Unit]
startUnits rows = zipWith number [0 ..] (concat (zipWith row [0 ..] rows))
  where
    row y line = concat (zipWith (cell y) [0 ..] line)
    cell y x c
      | c >= '1' && c <= '4' = [Unit x y 10 4 (fromEnumChar c - 49) 0]
      | c == 'r' = [Unit x y 7 4 4 0]
      | c == 'n' = [Unit x y 5 3 5 0]
      | c == 'C' = [Unit x y 16 4 6 0]
      | otherwise = []
    number i (Unit x y h a k _) = Unit x y h a k i

-- the code of a digit character, without Data.Char
fromEnumChar :: Char -> Int
fromEnumChar c = 48 + length (takeWhile (/= c) "0123456789")

clean :: [String] -> [String]
clean = map (map floorOf)
  where floorOf c = if c `elem` "1234rnC" then '.' else c

mission :: Int -> Int -> Game
mission n won = Game 1 n rows (startUnits (maps !! n)) 1 1 (-1) (n * 977 + 3) 0 [] "" won []
  where rows = clean (maps !! n)

appStart :: Int -> Game
appStart best = Game 0 0 [] [] 0 0 (-1) 1 0 [] "" best []

appBest :: Game -> Int
appBest (Game _ _ _ _ _ _ _ _ _ _ _ won _) = won

-- ---------------- walking and shooting ----------------
-- every place a unit can reach with its action points, and the steps to get there
reachSteps :: [String] -> [Unit] -> Unit -> [((Int, Int), Int)]
reachSteps rows us u = flood open (uap u) (ux u, uy u)
  where open (x, y) = not (blocksMove (tileAt rows x y)) && null (unitAt us x y)

reachable :: [String] -> [Unit] -> Unit -> [(Int, Int)]
reachable rows us u = map fst (reachSteps rows us u)

-- walking distance from start to every open place up to limit steps away: [((x, y), steps)]
flood :: ((Int, Int) -> Bool) -> Int -> (Int, Int) -> [((Int, Int), Int)]
flood open limit start = go 0 [start] [start]
  where
    go d frontier seen =
      let fresh = dedupe [ q | (x, y) <- frontier, q <- [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
                             , open q, not (q `elem` seen) ]
      in map (\p -> (p, d)) frontier ++ (if null fresh || d >= limit then [] else go (d + 1) fresh (seen ++ fresh))

dedupe :: [(Int, Int)] -> [(Int, Int)]
dedupe [] = []
dedupe (p:ps) = p : dedupe (filter (/= p) ps)

-- steps along the shortest way (Manhattan is enough on these small open maps)
stepsTo :: Unit -> Int -> Int -> Int
stepsTo u x y = abs (ux u - x) + abs (uy u - y)

-- can a bullet fly from a to b? walls stop it
sees :: [String] -> Unit -> Unit -> Bool
sees rows a b = all (\(x, y) -> tileAt rows x y /= '#') (between (ux a) (uy a) (ux b) (uy b))

between :: Int -> Int -> Int -> Int -> [(Int, Int)]
between x0 y0 x1 y1 = [ (x0 + roundDiv (dx * i) n, y0 + roundDiv (dy * i) n) | i <- [1 .. n - 1] ]
  where
    dx = x1 - x0
    dy = y1 - y0
    n = max (abs dx) (abs dy)

roundDiv :: Int -> Int -> Int
roundDiv a b = round (fromIntegral a / fromIntegral b)

-- cover: a crate, sandbag or wall right next to the target, on the shooter's side
covered :: [String] -> Unit -> Unit -> Bool
covered rows shooter target = any guard [(1, 0), (-1, 0), (0, 1), (0, -1)]
  where
    guard (dx, dy) = tileAt rows (ux target + dx) (uy target + dy) `elem` "cs#"
                     && dx * (ux shooter - ux target) + dy * (uy shooter - uy target) > 0

aim :: Unit -> Int
aim u = [75, 75, 75, 75, 60, 78, 70] !! ukind u

range :: Unit -> Int
range u = if ukind u == 5 then 14 else 9

hitChance :: [String] -> Unit -> Unit -> Int
hitChance rows a b = max 5 (min 95 (aim a - 3 * dist - (if covered rows a b then 30 else 0)))
  where dist = max (abs (ux a - ux b)) (abs (uy a - uy b))

canShoot :: [String] -> Unit -> Unit -> Bool
canShoot rows a b = alive b && mine a /= mine b && uap a >= 2 && sees rows a b
                    && max (abs (ux a - ux b)) (abs (uy a - uy b)) <= range a

-- a shot: returns the new units, effects, seed and a message
shoot :: [String] -> Unit -> Unit -> [Unit] -> Int -> ([Unit], [Fx], Int, String)
shoot rows a b us seed = (map change us, fx, seed2, msg)
  where
    (roll, seed1) = rand seed 100
    (dmg0, seed2) = rand seed1 3
    hit = roll < hitChance rows a b
    dmg = dmg0 + (if ukind a == 5 then 4 else 3)
    change u
      | unum u == unum a = Unit (ux u) (uy u) (uhp u) (uap u - 2) (ukind u) (unum u)
      | unum u == unum b && hit = Unit (ux u) (uy u) (uhp u - dmg) (uap u) (ukind u) (unum u)
      | otherwise = u
    down = hit && uhp b - dmg <= 0
    fx = Fx (ux a) (uy a) 16 8 : (if hit then [Fx (ux b) (uy b) 17 30] else [])
    msg = if not hit then "miss" else if down then "down" else "hit"

walk :: [String] -> Unit -> Int -> Int -> [Unit] -> [Unit]
walk rows a x y us = map step us
  where
    cost = case lookup (x, y) (reachSteps rows us a) of
      Just d -> d
      Nothing -> stepsTo a x y
    step u = if unum u == unum a then Unit x y (uhp u) (uap u - cost) (ukind u) (unum u) else u

-- ---------------- your turn ----------------
moveCursor :: Pad -> Int -> Int -> (Int, Int)
moveCursor p cx cy
  | clicked p = (mx `div` 16, min 9 (my `div` 16))
  | otherwise = (clamp 0 19 (cx + dx), clamp 0 9 (cy + dy))
  where
    (mx, my) = mouseAt p
    dx = (if pressed bRight p then 1 else 0) - (if pressed bLeft p then 1 else 0)
    dy = (if pressed bDown p then 1 else 0) - (if pressed bUp p then 1 else 0)

clamp :: Int -> Int -> Int -> Int
clamp lo hi v = max lo (min hi v)

picked :: [Unit] -> Int -> [Unit]
picked us n = filter (\u -> unum u == n && alive u) us

yourTurn :: Pad -> Game -> Game
yourTurn p (Game ph n rows us cx cy sel seed t fx msg won reach)
  | pressed bD p || pressed bStart p = Game 3 n rows us cx cy 0 seed 0 fx "their_turn" won []
  | pressed bB p = Game ph n rows us cx2 cy2 (-1) seed t fx msg won []
  | act = choose (unitAt us cx2 cy2) (picked us sel)
  | otherwise = Game ph n rows us cx2 cy2 sel seed t fx msg won reach
  where
    (cx2, cy2) = moveCursor p cx cy
    act = pressed bA p || clicked p
    choose (u:_) _ | mine u && uap u > 0 = Game ph n rows us cx2 cy2 (unum u) seed t fx "" won (reachable rows us u)
    choose (u:_) (a:_)
      | canShoot rows a u =
          let (us2, newFx, seed2, m) = shoot rows a u us seed
          in checkEnd (Game ph n rows us2 cx2 cy2 (unum a) seed2 t (newFx ++ fx) m won (reachable rows us2 (head (picked us2 (unum a)))))
      | otherwise = Game ph n rows us cx2 cy2 sel seed t fx "cant_shoot" won reach
    choose [] (a:_)
      | (cx2, cy2) `elem` reach && (cx2, cy2) /= (ux a, uy a) =
          let us2 = walk rows a cx2 cy2 us
          in Game ph n rows us2 cx2 cy2 sel seed t fx "" won (reachable rows us2 (head (picked us2 sel)))
    choose _ _ = Game ph n rows us cx2 cy2 sel seed t fx msg won reach

-- ---------------- their turn ----------------
theirTurn :: Game -> Game
theirTurn (Game ph n rows us cx cy i seed t fx msg won reach)
  | t < 24 = Game ph n rows us cx cy i seed (t + 1) fx msg won reach
  | i >= length us = Game 2 n rows (map refill us) cx cy (-1) seed 0 fx "your_turn" won []
  | not (alive e) || mine e = Game ph n rows us cx cy (i + 1) seed 24 fx msg won reach
  | otherwise = checkEnd (enemyActs (Game ph n rows us cx cy i seed 0 fx msg won reach) e)
  where
    e = us !! i
    refill u = Unit (ux u) (uy u) (uhp u) (if ukind u == 5 then 3 else 4) (ukind u) (unum u)

enemyActs :: Game -> Unit -> Game
enemyActs (Game ph n rows us cx cy i seed t fx msg won reach) e =
  case targets of
    (m:_) ->
      let (us2, newFx, seed2, res) = shoot rows e m us seed
          e2 = head (filter (\u -> unum u == unum e) us2)
          (us3, fx3, seed3, res3) = if canShootAny e2 us2 then shoot rows e2 (head (targetsOf e2 us2)) us2 seed2 else (us2, [], seed2, res)
      in Game ph n rows us3 cx cy (i + 1) seed3 t (fx3 ++ newFx ++ fx) ("enemy_" ++ res3) won reach
    [] ->
      let goal = nearest e (filter (\u -> alive u && mine u) us)
          options = reachable rows us e
          best = foldl (closer goal) (ux e, uy e) options
          us2 = walk rows e (fst best) (snd best) us
          e2 = head (filter (\u -> unum u == unum e) us2)
      in case targetsOf e2 us2 of
           (m:_) -> let (us3, fx3, seed3, res) = shoot rows e2 m us2 seed
                    in Game ph n rows us3 cx cy (i + 1) seed3 t (fx3 ++ fx) ("enemy_" ++ res) won reach
           [] -> Game ph n rows us2 cx cy (i + 1) seed t fx msg won reach
  where
    targets = targetsOf e us
    canShootAny u vs = not (null (targetsOf u vs))
    targetsOf u vs = filter (canShoot rows u) vs
    nearest u vs = foldl (\a b -> if stepsTo u (ux b) (uy b) < stepsTo u (ux a) (uy a) then b else a) (head vs) vs
    closer g a b = if dist2 g b < dist2 g a then b else a
    field = flood (\(x, y) -> not (blocksMove (tileAt rows x y))) 99 (ux goalOf, uy goalOf)
    goalOf = nearest e (filter (\u -> alive u && mine u) us)
    dist2 _ p = case lookup p field of
      Just d -> d
      Nothing -> 999

checkEnd :: Game -> Game
checkEnd (Game ph n rows us cx cy i seed t fx msg won reach)
  | not (any (\u -> alive u && not (mine u)) us) =
      if n == 3 then Game 6 n rows us cx cy i seed 0 fx "victory" (max won 4) []
      else Game 4 n rows us cx cy i seed 0 fx "cleared" (max won (n + 1)) []
  | not (any (\u -> alive u && mine u) us) = Game 5 n rows us cx cy i seed 0 fx "lost" won []
  | otherwise = Game ph n rows us cx cy i seed t fx msg won reach

-- ---------------- the loop ----------------
appStep :: Pad -> Game -> Game
appStep p g = tick (advance p g)

tick :: Game -> Game
tick (Game ph n rows us cx cy i seed t fx msg won reach) =
  Game ph n rows us cx cy i seed t (filter alive' (map age fx)) msg won reach
  where
    age (Fx x y s f) = Fx x y s (f - 1)
    alive' (Fx _ _ _ f) = f > 0

advance :: Pad -> Game -> Game
advance p g@(Game ph n rows us cx cy i seed t fx msg won reach)
  | ph == 0 = if go then mission (min won 3) won else g
  | ph == 1 = if go then Game 2 n rows us cx cy (-1) seed 0 fx "your_turn" won [] else g
  | ph == 2 = yourTurn p g
  | ph == 3 = theirTurn g
  | ph == 4 = if go then mission (n + 1) won else g
  | ph == 5 = if go then mission n won else g
  | otherwise = if go then appStart won else g
  where go = pressed bA p || pressed bStart p

-- ---------------- drawing ----------------
tileShapes :: Int -> Int -> Char -> [Shape]
tileShapes x y c = map (\s -> Sprite s (x * 16) (y * 16)) (sprites c)
  where
    sprites ch
      | ch == '#' = [2]
      | ch == 'c' = [0, 3]
      | ch == 's' = [0, 4]
      | ch == '~' = [5]
      | ch == ',' = [1]
      | ch == 'x' = [6]
      | otherwise = [0]

unitShapes :: Unit -> [Shape]
unitShapes u
  | not (alive u) = [Gore 17 px py, Sprite 18 px py]
  | otherwise = [ (if mine u then Sprite else Flip) sprite px py
                , Box px (py - 3) 14 2 0
                , Box px (py - 3) (uhp u * 14 `div` maxHp) 2 (if mine u then 11 else 8) ]
  where
    px = ux u * 16
    py = uy u * 16
    sprite = [8, 9, 10, 11, 12, 13, 14] !! ukind u
    maxHp = [10, 10, 10, 10, 7, 5, 16] !! ukind u

appDraw :: Game -> [Shape]
appDraw (Game ph n rows us cx cy sel seed t fx msg won reach)
  | ph == 0 = [ Fill 1, Big 8 40 40 1, Label "title" "" 100 40 10, Label "tagline" "" 20 66 7
              , Label "keys1" "" 20 86 6, Label "keys2" "" 20 96 6, Label "press" "" 120 130 10
              , Label "won" (show won ++ "/4") 20 112 13 ]
  | otherwise = [Fill 0] ++ concat (zipWith row [0 ..] rows) ++ reachDots ++ concatMap unitShapes us
                ++ map fxShape fx ++ cursor ++ hud ++ banner
  where
    row y line = concat (zipWith (\x c -> tileShapes x y c) [0 ..] line)
    reachDots = map (\(x, y) -> Box (x * 16 + 6) (y * 16 + 6) 4 4 11) reach
    fxShape (Fx x y s _) = if s == 17 then Gore s (x * 16) (y * 16) else Sprite s (x * 16) (y * 16)
    cursor = [Frame (cx * 16) (cy * 16) 16 16 (if (t `div` 15) `mod` 2 == 0 then 7 else 10)]
             ++ map (\u -> Frame (ux u * 16 - 1) (uy u * 16 - 1) 18 18 11) (picked us sel)
    hud = [Box 0 160 320 20 17] ++ unitInfo ++ [Label "mission" (" " ++ show (n + 1) ++ "/4") 220 166 7]
    unitInfo = case (picked us sel, unitAt us cx cy) of
      (a:_, b:_) | not (mine b) && canShoot rows a b ->
        [Label "chance" (" " ++ show (hitChance rows a b) ++ "%") 4 166 10]
      (a:_, _) -> [Label "ap" (" " ++ show (uap a) ++ "  HP " ++ show (uhp a)) 4 166 11]
      _ -> [Label (if ph == 3 then "their_turn" else "pick") "" 4 166 6]
    banner
      | ph == 1 = box ++ [Label ("brief" ++ show n) "" 24 62 7, Label "press" "" 24 80 10]
      | ph == 4 = box ++ [Label "cleared" "" 24 62 11, Label "press" "" 24 80 10]
      | ph == 5 = box ++ [Label "lost" "" 24 62 8, Label "press" "" 24 80 10]
      | ph == 6 = box ++ [Label "victory" "" 24 62 10, Label "press" "" 24 80 10]
      | msg /= "" = [Box 0 0 320 12 0, Label msg "" 4 2 10] -- row 0 is always wall
      | otherwise = []
    box = [Box 16 54 288 38 0, Frame 16 54 288 38 13]
