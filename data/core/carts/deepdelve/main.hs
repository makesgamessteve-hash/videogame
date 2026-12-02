-- Deepdelve - a roguelike for the KITE-32, written in KITE Haskell.
-- Five floors down, a guardian holds the Ember Heart. Every floor is made new from a
-- seed, you see only what is in your light, and when you die you start again.
--
-- Arrows: walk (walk into a monster to fight it).  A: take the stairs, or wait a turn.
-- B: your pack (A uses, B closes).  D: the message log.
--
-- The whole game is one pure value: appStep makes the next game from the last one and
-- the buttons, and appDraw turns a game into shapes.
import Kite
import Data.Array

-- ---------------- the world ----------------
-- x, y, hit points, most hit points, might, weapon (-1 none), armour (-1 none), food, gold,
-- pack (item kinds), confused turns, kills, score
data Hero = Hero Int Int Int Int Int Int Int Int Int [Int] Int Int Int

-- kind, x, y, hit points, mood (0 asleep, 1 hunting, 2 fleeing), number
data Mon = Mon Int Int Int Int Int Int

-- kind, x, y
data Item = Item Int Int Int

-- x, y, sprite (negative: a number that floats up), frames left
data Fx = Fx Int Int Int Int

-- the map, the places you remember, the places you see now
data Level = Level (Array Int Char) (Array Int Bool) (Array Int Bool)

-- phase (0 title, 1 play, 2 pack, 3 dead, 4 won, 5 log), depth, level, hero, monsters, items, seed,
-- messages (newest first), menu, timer, effects, potion lore (colour of each kind, then 1 if known),
-- best (depth * 10000 + score), turns, sounds (frequency, hundredths, wave)
data Game = Game Int Int Level Hero [Mon] [Item] Int [[String]] Int Int [Fx] [Int] Int Int [(Int, Int, Int)]

mapW, mapH, viewW, viewH, light :: Int
mapW = 40
mapH = 24
viewW = 20
viewH = 10
light = 6

idx :: Int -> Int -> Int
idx x y = y * mapW + x

inside :: Int -> Int -> Bool
inside x y = x >= 0 && y >= 0 && x < mapW && y < mapH

clamp :: Int -> Int -> Int -> Int
clamp lo hi v = max lo (min hi v)

-- random numbers from a seed: (number below n, next seed)
rand :: Int -> Int -> (Int, Int)
rand seed n = ((next `div` 65536) `mod` max 1 n, next)
  where next = (seed * 1103515245 + 12345) `mod` 2147483648

-- ---------------- the rules ----------------
-- monsters: 0 rat, 1 kobold archer, 2 imp, 3 wolf, 4 skeleton, 5 orc, 6 dark mage, 7 the guardian
monHp, monAtk, monDef, monScore :: Int -> Int
monHp k = [4, 5, 7, 6, 11, 15, 9, 60] !! k
monAtk k = [1, 2, 2, 2, 3, 4, 4, 6] !! k
monDef k = [0, 0, 1, 0, 1, 2, 1, 2] !! k
monScore k = [5, 10, 12, 10, 20, 30, 30, 300] !! k

ranged, coward, pack :: Int -> Bool
ranged k = k == 1 || k == 6
coward k = k == 2
pack k = k == 3

-- items: 0-4 potions (healing, might, vigour, poison, confusion), 5-7 scrolls (teleport, map, fire),
-- 8-10 weapons (dagger, sword, axe), 11-13 armour (leather, mail, plate), 14 food, 15 gold, 16 the Ember Heart
isPotion, isWeapon, isArmour :: Int -> Bool
isPotion k = k < 5
isWeapon k = k >= 8 && k <= 10
isArmour k = k >= 11 && k <= 13

weaponBonus, armourBonus :: Int -> Int
weaponBonus k = if isWeapon k then [1, 3, 5] !! (k - 8) else 0
armourBonus k = if isArmour k then [1, 2, 4] !! (k - 11) else 0

-- the name of an item: potions you have not tried go by their colour
itemName :: [Int] -> Int -> String
itemName lore k
  | isPotion k && lore !! (k + 5) == 0 = "@col" ++ show (lore !! k)
  | otherwise = "@item" ++ show k

itemSprite :: [Int] -> Int -> Int
itemSprite lore k
  | isPotion k = 17 + lore !! k
  | k < 8 = 22
  | otherwise = 15 + k

-- ---------------- making a floor ----------------
data Room = Room Int Int Int Int

placeRooms :: Int -> Int -> [Room] -> ([Room], Int)
placeRooms seed tries rooms
  | tries == 0 || length rooms >= 9 = (reverse rooms, seed)
  | fits = placeRooms s4 (tries - 1) (Room x y w h : rooms)
  | otherwise = placeRooms s4 (tries - 1) rooms
  where
    (w0, s1) = rand seed 6
    (h0, s2) = rand s1 4
    w = w0 + 4
    h = h0 + 3
    (x0, s3) = rand s2 (mapW - w - 2)
    (y0, s4) = rand s3 (mapH - h - 2)
    x = x0 + 1
    y = y0 + 1
    fits = all apart rooms
    apart (Room a b c d) = x + w + 1 < a || a + c + 1 < x || y + h + 1 < b || b + d + 1 < y

roomCells :: Room -> [Int]
roomCells (Room x y w h) = [idx a b | b <- [y .. y + h - 1], a <- [x .. x + w - 1]]

centre :: Room -> (Int, Int)
centre (Room x y w h) = (x + w `div` 2, y + h `div` 2)

span' :: Int -> Int -> [Int]
span' a b = if a <= b then [a .. b] else [b .. a]

corridor :: Room -> Room -> [Int]
corridor r1 r2 = [idx x y1 | x <- span' x1 x2] ++ [idx x2 y | y <- span' y1 y2]
  where
    (x1, y1) = centre r1
    (x2, y2) = centre r2

-- a spot inside a room (not the first one, where you start): (x, y, next seed)
spot :: [Room] -> Int -> (Int, Int, Int)
spot rooms seed = (x + dx, y + dy, s3)
  where
    (r, s1) = rand seed (length rooms - 1)
    Room x y w h = rooms !! (r + 1)
    (dx, s2) = rand s1 w
    (dy, s3) = rand s2 h

monsterKinds :: Int -> [Int]
monsterKinds d = [[0, 0, 1, 0], [0, 1, 3, 2], [1, 2, 3, 4], [2, 3, 4, 5, 6], [4, 5, 6, 3, 5]] !! (d - 1)

itemKinds :: Int -> [Int]
itemKinds d = [ [0, 1, 2, 3, 4, 5, 6, 8, 8, 11, 14, 15, 15]
              , [0, 1, 2, 3, 4, 5, 6, 7, 9, 9, 11, 14, 15, 15]
              , [0, 0, 1, 2, 3, 4, 5, 6, 7, 9, 12, 14, 15]
              , [0, 0, 1, 2, 3, 4, 5, 7, 10, 12, 14, 15]
              , [0, 0, 1, 2, 3, 4, 7, 7, 10, 13, 14, 15] ] !! (d - 1)

spawnMons :: Int -> [Room] -> Int -> Int -> [Mon] -> ([Mon], Int)
spawnMons d rooms n seed acc
  | n <= 0 = (acc, seed)
  | pack k = spawnMons d rooms (n - 3) s2 (wolves ++ acc)
  | otherwise = spawnMons d rooms (n - 1) s2 (Mon k x y (monHp k) 0 (length acc) : acc)
  where
    kinds = monsterKinds d
    (ki, s1) = rand seed (length kinds)
    k = kinds !! ki
    (x, y, s2) = spot rooms s1
    wolves = [Mon 3 (x + dx) y (monHp 3) 0 (length acc + dx) | dx <- [0, 1, 2], inRoom (x + dx)]
    inRoom a = any (\(Room rx ry rw rh) -> a >= rx && a < rx + rw && y >= ry && y < ry + rh) rooms

spawnItems :: Int -> [Room] -> Int -> Int -> [Item] -> ([Item], Int)
spawnItems d rooms n seed acc
  | n <= 0 = (acc, seed)
  | otherwise = spawnItems d rooms (n - 1) s2 (Item k x y : acc)
  where
    kinds = itemKinds d
    (ki, s1) = rand seed (length kinds)
    k = if n == 1 then 14 else kinds !! ki -- one meal on every floor
    (x, y, s2) = spot rooms s1

-- a new floor: the level, where you start, monsters, items and the next seed
makeFloor :: Int -> Int -> (Level, (Int, Int), [Mon], [Item], Int)
makeFloor d seed = (Level tiles unseen unseen, centre (head rooms), mons2, items, s3)
  where
    (rooms, s1) = placeRooms seed 90 []
    pairs = zip rooms (tail rooms)
    extra = zip rooms (drop 2 rooms)
    halls = concatMap (\(a, b) -> corridor a b) (pairs ++ take 2 extra)
    floors = concatMap roomCells rooms
    (sx, sy) = centre (last rooms)
    stairs = if d < 5 then [(idx sx sy, '>')] else []
    tiles = solid // ([(i, ',') | i <- halls] ++ [(i, '.') | i <- floors] ++ stairs)
    (mons, s2) = spawnMons d rooms (3 + d * 5 `div` 2) s1 []
    mons2 = if d == 5 then Mon 7 sx sy (monHp 7) 0 99 : mons else mons
    (items, s3) = spawnItems d rooms (5 + d) s2 []

-- empty maps to start from (made once)
solid :: Array Int Char
solid = listArray (0, mapW * mapH - 1) (replicate (mapW * mapH) '#')

unseen :: Array Int Bool
unseen = listArray (0, mapW * mapH - 1) (replicate (mapW * mapH) False)

far :: Array Int Int
far = listArray (0, mapW * mapH - 1) (replicate (mapW * mapH) 99)

-- ---------------- seeing ----------------
opaque :: Char -> Bool
opaque c = c == '#'

between :: Int -> Int -> Int -> Int -> [(Int, Int)]
between x0 y0 x1 y1 = [ (x0 + roundDiv (dx * i) n, y0 + roundDiv (dy * i) n) | i <- [1 .. n - 1] ]
  where
    dx = x1 - x0
    dy = y1 - y0
    n = max (abs dx) (abs dy)

roundDiv :: Int -> Int -> Int
roundDiv a b = (2 * a + b) `div` (2 * b)

clearLine :: Array Int Char -> Int -> Int -> Int -> Int -> Bool
clearLine m x0 y0 x1 y1 = all (\(x, y) -> not (opaque (m ! idx x y))) (between x0 y0 x1 y1)

-- what you see from (hx, hy): every cell in your light with nothing in the way
look :: Level -> Int -> Int -> Level
look (Level m seen _) hx hy = Level m (seen // lit) (unseen // lit)
  where
    lit = [ (idx x y, True) | y <- [max 0 (hy - light) .. min (mapH - 1) (hy + light)]
                            , x <- [max 0 (hx - light) .. min (mapW - 1) (hx + light)]
                            , (x - hx) * (x - hx) + (y - hy) * (y - hy) <= light * light + light
                            , clearLine m hx hy x y ]

visible :: Level -> Int -> Int -> Bool
visible (Level _ _ v) x y = v ! idx x y

tileAt :: Level -> Int -> Int -> Char
tileAt (Level m _ _) x y = if inside x y then m ! idx x y else '#'

walkable :: Level -> Int -> Int -> Bool
walkable lv x y = tileAt lv x y /= '#'

-- walking steps from (x, y) to every place up to 10 steps away (99: farther)
field :: Level -> Int -> Int -> Array Int Int
field lv x y = go 0 [idx x y] (far // [(idx x y, 0)])
  where
    go d frontier arr
      | null frontier || d >= 10 = arr
      | otherwise = go (d + 1) uniq (arr // [(j, d + 1) | j <- uniq])
      where
        fresh = [ j | i <- frontier, j <- around i, arr ! j == 99 ]
        marks = arr // zip fresh [1000 ..] -- the last mark wins, so each place is kept once
        uniq = [ j | (j, k) <- zip fresh [1000 ..], marks ! j == k ]
    around i = [ idx a b | (a, b) <- [(i `mod` mapW + 1, i `div` mapW), (i `mod` mapW - 1, i `div` mapW)
                                       , (i `mod` mapW, i `div` mapW + 1), (i `mod` mapW, i `div` mapW - 1)]
                         , walkable lv a b ]

-- ---------------- small helpers ----------------
monAt :: [Mon] -> Int -> Int -> [Mon]
monAt ms x y = filter (\(Mon _ a b _ _ _) -> a == x && b == y) ms

itemAt :: [Item] -> Int -> Int -> [Item]
itemAt is x y = filter (\(Item _ a b) -> a == x && b == y) is

say :: [String] -> Game -> Game
say m (Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed (take 30 (m : msgs)) menu t fx lore best turns sfxs

sound :: Int -> Int -> Int -> Game -> Game
sound f len wave (Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t fx lore best turns ((f, len, wave) : sfxs)

addFx :: Fx -> Game -> Game
addFx e (Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t (e : fx) lore best turns sfxs

heroOf :: Game -> Hero
heroOf (Game _ _ _ h _ _ _ _ _ _ _ _ _ _ _) = h

withHero :: Hero -> Game -> Game
withHero h (Game ph d lv _ ms is seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs

withMons :: [Mon] -> Game -> Game
withMons ms (Game ph d lv h _ is seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs

withSeed :: Int -> Game -> Game
withSeed seed (Game ph d lv h ms is _ msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs

roll :: Int -> Game -> (Int, Game)
roll n g@(Game _ _ _ _ _ _ seed _ _ _ _ _ _ _ _) = (r, withSeed s g)
  where (r, s) = rand seed n

hurtHero :: Int -> Game -> Game
hurtHero dmg g = withHero (Hero x y (hp - dmg) mhp mi w a f gold inv c k sc) (addFx (Fx 0 0 99 10) (addFx (Fx x y (negate dmg) 30) g))
  where Hero x y hp mhp mi w a f gold inv c k sc = heroOf g

-- ---------------- starting ----------------
appStart :: Int -> Game
appStart best = Game 0 0 (Level e eb eb) (Hero 0 0 1 1 0 0 0 0 0 [] 0 0 0) [] [] 7 [] 0 0 [] [] best 0 []
  where
    e = listArray (0, 0) "#"
    eb = listArray (0, 0) [False]

appBest :: Game -> Int
appBest (Game _ _ _ _ _ _ _ _ _ _ _ _ best _ _) = best

newGame :: Int -> Int -> Game
newGame best seed0 = enterFloor 1 (Game 1 0 (Level e eb eb) hero [] [] seed1 [] 0 0 [] lore best 0 [])
  where
    e = listArray (0, 0) "#"
    eb = listArray (0, 0) [False]
    hero = Hero 0 0 24 24 0 (-1) (-1) 900 0 [14] 0 0 0
    (lore, seed1) = shuffle seed0 [0, 1, 2, 3, 4]

-- the colours of the five potions, in a new order for every game, then five "not known yet"
shuffle :: Int -> [Int] -> ([Int], Int)
shuffle seed xs = go seed xs []
  where
    go s [] acc = (acc ++ [0, 0, 0, 0, 0], s)
    go s ys acc = let (i, s2) = rand s (length ys)
                  in go s2 (take i ys ++ drop (i + 1) ys) (acc ++ [ys !! i])

enterFloor :: Int -> Game -> Game
enterFloor d (Game _ _ _ (Hero _ _ hp mhp mi w a f gold inv c k sc) _ _ seed msgs menu t fx lore best turns sfxs) =
  say ["@floor", " " ++ show d] (sound 220 30 0 (Game 1 d (look lv x y) hero ms is seed2 msgs menu t [] lore best2 turns sfxs))
  where
    (lv, (x, y), ms, is, seed2) = makeFloor d seed
    hero = Hero x y hp mhp mi w a f gold inv c k (sc + (if d > 1 then 50 else 0))
    best2 = max best (d * 10000 + min 9999 sc)

-- ---------------- your turn ----------------
appStep :: Pad -> Game -> Game
appStep p g = advance p (tick g)

tick :: Game -> Game
tick (Game ph d lv h ms is seed msgs menu t fx lore best turns _) =
  Game ph d lv h ms is seed msgs menu (t + 1) (filter alive' (map age fx)) lore best turns []
  where
    age (Fx x y s f) = Fx x y s (f - 1)
    alive' (Fx _ _ _ f) = f > 0

advance :: Pad -> Game -> Game
advance p g@(Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs)
  | ph == 0 = if go then newGame best (seed + t * 7919) else g
  | ph == 2 = packInput p g
  | ph == 5 = if pressed bD p || pressed bB p || go then Game 1 d lv h ms is seed msgs menu t fx lore best turns sfxs else g
  | ph == 3 || ph == 4 = if go && t > 60 then Game 0 0 lv h [] [] seed [] 0 0 [] lore best 0 [] else g
  | pressed bB p = Game 2 d lv h ms is seed msgs 0 t fx lore best turns sfxs
  | pressed bD p = Game 5 d lv h ms is seed msgs menu t fx lore best turns sfxs
  | otherwise = heroInput p g
  where go = pressed bA p || pressed bStart p

heroInput :: Pad -> Game -> Game
heroInput p g@(Game _ d lv (Hero x y _ _ _ _ _ _ _ _ c _ _) _ _ _ _ _ _ _ _ _ _ _)
  | dx /= 0 || dy /= 0 = if c > 0 then confusedStep g else bump dx dy g
  | pressed bA p && tileAt lv x y == '>' = enterFloor (d + 1) (sound 180 40 3 g)
  | pressed bA p || pressed bC p = endTurn (rest g)
  | otherwise = g
  where
    dx = (if pressed bRight p then 1 else 0) - (if pressed bLeft p then 1 else 0)
    dy = if dx /= 0 then 0 else (if pressed bDown p then 1 else 0) - (if pressed bUp p then 1 else 0)

confusedStep :: Game -> Game
confusedStep g = bump ([1, -1, 0, 0] !! r) ([0, 0, 1, -1] !! r) (say ["@dizzy"] g2)
  where (r, g2) = roll 4 g

-- waiting heals: quickly when no monster is in sight
rest :: Game -> Game
rest g@(Game _ _ lv _ ms _ _ _ _ _ _ _ _ turns _) =
  if calm || turns `mod` 3 == 0 then withHero (Hero x y (min mhp (hp + 1)) mhp mi w a f gold inv c k sc) g else g
  where
    Hero x y hp mhp mi w a f gold inv c k sc = heroOf g
    calm = not (any (\(Mon _ a2 b2 _ _ _) -> visible lv a2 b2) ms)

-- walk one step, or fight what stands there
bump :: Int -> Int -> Game -> Game
bump dx dy g@(Game _ _ lv (Hero x y hp mhp mi w a f gold inv c k sc) ms _ _ _ _ _ _ _ _ _ _) =
  case monAt ms nx ny of
    (m:_) -> endTurn (attack m g)
    [] | walkable lv nx ny -> endTurn (pickUp (withHero (Hero nx ny hp mhp mi w a f gold inv c k sc) g))
       | otherwise -> g
  where
    nx = x + dx
    ny = y + dy

attack :: Mon -> Game -> Game
attack (Mon kind mx my mhp mood n) g
  | hitRoll >= 85 = sound 140 6 4 (say ["@you_miss", " ", monName kind] g2)
  | mhp - dmg <= 0 = kill (Mon kind mx my mhp mood n) dmg g3
  | otherwise = sound 300 6 1 (addFx (Fx mx my 33 8) (addFx (Fx mx my (negate dmg) 30)
                  (withMons (map hurt ms) (say ["@you_hit", " ", monName kind, " (" ++ show dmg ++ ")"] g3))))
  where
    (hitRoll, g2) = roll 100 g
    (extra, g3) = roll 3 g2
    Hero _ _ _ _ mi w _ _ _ _ _ _ _ = heroOf g
    dmg = max 1 (2 + mi + weaponBonus w + extra - monDef kind)
    Game _ _ _ _ ms _ _ _ _ _ _ _ _ _ _ = g
    hurt (Mon k2 a b hp2 md n2) = if n2 == n then Mon k2 a b (hp2 - dmg) (if coward k2 && (hp2 - dmg) * 2 < monHp k2 then 2 else max md 1) n2 else Mon k2 a b hp2 md n2

monName, monSubject :: Int -> String
monName k = "@mono" ++ show k
monSubject k = "@mon" ++ show k

kill :: Mon -> Int -> Game -> Game
kill (Mon kind mx my _ _ n) dmg g =
  sound 90 20 4 (addFx (Fx mx my 32 900) (addFx (Fx mx my 36 900) (addFx (Fx mx my (negate dmg) 30)
    (say ["@you_kill", " ", monName kind, " +" ++ show (monScore kind)] (withItems drop' (withMons rest' (withHero hero2 g)))))))
  where
    Game _ _ _ (Hero x y hp mhp mi w a f gold inv c k sc) ms is _ _ _ _ _ _ _ _ _ = g
    rest' = filter (\(Mon _ _ _ _ _ n2) -> n2 /= n) ms
    up = (k + 1) `mod` 5 == 0 -- every fifth foe makes you tougher
    hero2 = Hero x y (if up then hp + 3 else hp) (if up then mhp + 3 else mhp) mi w a f gold inv c (k + 1) (sc + monScore kind)
    drop' = if kind == 7 then Item 16 mx my : is else is

withItems :: [Item] -> Game -> Game
withItems is (Game ph d lv h ms _ seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs

-- whatever lies where you stand goes into your pack (gold into your purse)
pickUp :: Game -> Game
pickUp g@(Game _ d lv (Hero x y hp mhp mi w a f gold inv c k sc) ms is _ _ _ _ _ lore _ _ _) =
  case itemAt is x y of
    (Item 16 _ _ : _) -> won (withItems [] g)
    (Item 15 _ _ : _) -> sound 900 6 3 (say ["@gold_msg", " +" ++ show coins]
                           (withItems (others) (withHero (Hero x y hp mhp mi w a f (gold + coins) inv c k (sc + coins)) g)))
    (Item kind _ _ : _)
      | length inv >= 12 -> say ["@pack_full"] g
      | otherwise -> sound 700 5 3 (say ["@you_take", " ", itemName lore kind]
                       (withItems others (withHero (Hero x y hp mhp mi w a f gold (inv ++ [kind]) c k sc) g)))
    [] -> g
  where
    others = filter (\(Item _ a2 b2) -> a2 /= x || b2 /= y) is
    coins = 5 + d * 5 + (x * 7 + y * 3) `mod` 10

won :: Game -> Game
won (Game _ d lv (Hero x y hp mhp mi w a f gold inv c k sc) ms is seed msgs menu t fx lore best turns sfxs) =
  sound 523 40 1 (sound 784 60 1 (say ["@got_heart"]
    (Game 4 d lv hero ms is seed msgs menu 0 fx lore (max best (60000 + min 9999 sc2)) turns sfxs)))
  where
    sc2 = sc + 1000
    hero = Hero x y hp mhp mi w a f gold inv c k sc2

-- after you act: the monsters act, you get hungry, and you look around
endTurn :: Game -> Game
endTurn g = checkDead (hunger (monstersAct g))

hunger :: Game -> Game
hunger (Game ph d lv (Hero x y hp mhp mi w a f gold inv c k sc) ms is seed msgs menu t fx lore best turns sfxs) =
  warn (Game ph d (look lv x y) (Hero x y hp2 mhp mi w a (max 0 (f - 1)) gold inv (max 0 (c - 1)) k sc) ms is seed msgs menu t fx lore best (turns + 1) sfxs)
  where
    hp2 = if f <= 0 && turns `mod` 4 == 0 then hp - 1 else hp
    warn g2 = if f == 100 then say ["@hungry_msg"] g2 else if f == 1 then say ["@starving_msg"] g2 else g2

checkDead :: Game -> Game
checkDead g@(Game _ d lv h@(Hero _ _ hp _ _ _ _ _ _ _ _ _ sc) ms is seed msgs menu t fx lore best turns sfxs)
  | hp <= 0 = sound 110 80 2 (say ["@you_die"] (Game 3 d lv h ms is seed msgs menu 0 fx lore (max best (d * 10000 + min 9999 sc)) turns sfxs))
  | otherwise = g

-- ---------------- the monsters ----------------
monstersAct :: Game -> Game
monstersAct g@(Game _ _ lv (Hero x y _ _ _ _ _ _ _ _ _ _ _) ms _ _ _ _ _ _ _ _ _ _) =
  foldl (actOne (field lv x y)) g (map (\(Mon _ _ _ _ _ n) -> n) ms)

monNumbered :: [Mon] -> Int -> [Mon]
monNumbered ms n = filter (\(Mon _ _ _ _ _ n2) -> n2 == n) ms

replaceMon :: Mon -> [Mon] -> [Mon]
replaceMon m@(Mon _ _ _ _ _ n) ms = map (\o@(Mon _ _ _ _ _ n2) -> if n2 == n then m else o) ms

dist :: Int -> Int -> Int -> Int -> Int
dist x0 y0 x1 y1 = max (abs (x0 - x1)) (abs (y0 - y1))

actOne :: Array Int Int -> Game -> Int -> Game
actOne df g n = case monNumbered ms n of
    (m:_) -> behave df m g
    [] -> g
  where Game _ _ _ _ ms _ _ _ _ _ _ _ _ _ _ = g

behave :: Array Int Int -> Mon -> Game -> Game
behave df m@(Mon kind mx my hp mood n) g@(Game ph _ lv (Hero hx hy _ _ _ _ _ _ _ _ _ _ _) ms _ _ _ _ _ _ _ _ turns _)
  | ph /= 1 = g
  | mood == 0 = if visible lv mx my && dist mx my hx hy <= light then wake m g else g
  | kind == 7 && turns `mod` 2 == 1 && not near = g -- the guardian is slow
  | kind == 7 && turns `mod` 4 == 0 && dist mx my hx hy <= 2 = burst m g
  | near && mood /= 2 = monAttack m g
  | ranged kind && visible lv mx my && dist mx my hx hy <= 5 = shoot m g
  | mood == 2 || (coward kind && hp * 2 < monHp kind) = moveMon df True m g
  | otherwise = moveMon df False m g
  where near = abs (mx - hx) + abs (my - hy) == 1

wake :: Mon -> Game -> Game
wake (Mon kind mx my hp _ n) g
  | pack kind = say ["@howl"] (withMons (map rouse ms) g)
  | otherwise = withMons (replaceMon (Mon kind mx my hp 1 n) ms) g
  where
    Game _ _ _ _ ms _ _ _ _ _ _ _ _ _ _ = g
    rouse o@(Mon k a b h md n2) = if pack k && dist a b mx my <= 8 then Mon k a b h 1 n2 else o

moveMon :: Array Int Int -> Bool -> Mon -> Game -> Game
moveMon df away (Mon kind mx my hp mood n) g@(Game _ _ lv (Hero hx hy _ _ _ _ _ _ _ _ _ _ _) ms _ _ _ _ _ _ _ _ _ _) =
  case filter free (sortBy better steps) of
    ((a, b):_) -> withMons (replaceMon (Mon kind a b hp mood n) ms) g
    [] -> g
  where
    steps = [(mx + 1, my), (mx - 1, my), (mx, my + 1), (mx, my - 1)]
    here = df ! idx mx my
    score (a, b) = df ! idx a b
    free (a, b) = walkable lv a b && null (monAt ms a b) && (a /= hx || b /= hy)
                  && (if away then score (a, b) > here || here >= 99 else score (a, b) < here)
    better p q = if away then score p >= score q else score p <= score q

-- a simple insertion sort (four steps at most)
sortBy :: (a -> a -> Bool) -> [a] -> [a]
sortBy _ [] = []
sortBy before (p:ps) = ins p (sortBy before ps)
  where
    ins q [] = [q]
    ins q (r:rs) = if before q r then q : r : rs else r : ins q rs

monAttack :: Mon -> Game -> Game
monAttack (Mon kind mx my hp mood n) g
  | r >= 75 = say [monSubject kind, "@misses"] g2
  | coward kind = sound 200 10 4 (say [monSubject kind, "@steals", " " ++ show stolen] (withMons (replaceMon (Mon kind ix iy hp 0 n) ms)
                    (withHero (Hero x y hp2 mhp mi w a f (gold - stolen) inv c k sc) (hurtHero dmg g4))))
  | otherwise = sound 160 8 4 (addFx (Fx x y 32 20) (say [monSubject kind, "@hits_you", " (" ++ show dmg ++ ")"] (hurtHero dmg g3)))
  where
    (r, g2) = roll 100 g
    (extra, g3) = roll 2 g2
    (ix, iy, g4) = randomFloor 40 g3 -- the imp vanishes with your gold
    Game _ _ _ (Hero x y hp0 mhp mi w a f gold inv c k sc) ms _ _ _ _ _ _ _ _ _ _ = g
    wolves = length (filter (\(Mon k2 a2 b2 _ md _) -> pack k2 && md == 1 && abs (a2 - x) + abs (b2 - y) == 1) ms)
    bonus = if pack kind then wolves - 1 else 0
    dmg = max 1 (monAtk kind + extra + bonus - armourBonus a)
    hp2 = hp0 - dmg
    stolen = min gold 15

shoot :: Mon -> Game -> Game
shoot (Mon kind mx my _ _ _) g
  | r >= 70 = addFx (Fx hx hy 34 8) (say [monSubject kind, "@shoots_miss"] g2)
  | otherwise = sound 260 10 2 (addFx (Fx hx hy 34 12) (say [monSubject kind, "@shoots", " (" ++ show dmg ++ ")"] (hurtHero dmg g3)))
  where
    (r, g2) = roll 100 g
    (extra, g3) = roll 2 g2
    Hero hx hy _ _ _ _ a _ _ _ _ _ _ = heroOf g
    dmg = max 1 (monAtk kind + extra - armourBonus a)

burst :: Mon -> Game -> Game
burst (Mon _ mx my _ _ _) g =
  sound 80 40 4 (addFx (Fx mx my 35 20) (say ["@mon7", "@breathes", " (4)"] (hurtHero 4 g)))

-- ---------------- your pack ----------------
packInput :: Pad -> Game -> Game
packInput p g@(Game ph d lv h@(Hero _ _ _ _ _ _ _ _ _ inv _ _ _) ms is seed msgs menu t fx lore best turns sfxs)
  | pressed bB p || null inv = Game 1 d lv h ms is seed msgs menu t fx lore best turns sfxs
  | pressed bUp p = Game ph d lv h ms is seed msgs ((menu - 1) `mod` length inv) t fx lore best turns sfxs
  | pressed bDown p = Game ph d lv h ms is seed msgs ((menu + 1) `mod` length inv) t fx lore best turns sfxs
  | pressed bA p = endTurn (useItem (min menu (length inv - 1)) (Game 1 d lv h ms is seed msgs menu t fx lore best turns sfxs))
  | pressed bC p = dropItem (min menu (length inv - 1)) (Game 1 d lv h ms is seed msgs menu t fx lore best turns sfxs)
  | otherwise = g

-- put an item down where you stand (if nothing lies there yet)
dropItem :: Int -> Game -> Game
dropItem i g@(Game _ _ _ (Hero x y hp mhp mi w a f gold inv c k sc) _ is _ _ _ _ _ lore _ _ _)
  | not (null (itemAt is x y)) = say ["@no_room"] g
  | otherwise = sound 250 6 3 (say ["@you_drop", " ", itemName lore kind]
                  (withItems (Item kind x y : is) (withHero (Hero x y hp mhp mi w a f gold (take i inv ++ drop (i + 1) inv) c k sc) g)))
  where kind = inv !! i

useItem :: Int -> Game -> Game
useItem i g@(Game ph d lv (Hero x y hp mhp mi w a f gold inv c k sc) ms is seed msgs menu t fx lore best turns sfxs)
  | isPotion kind = drink kind (know kind (withHero hero g))
  | kind == 5 = teleport (say ["@read5"] (withHero hero g))
  | kind == 6 = say ["@read6"] (withLevel (Level m (listArray (0, mapW * mapH - 1) (map (/= '#') (elems m))) v) (withHero hero g))
  | kind == 7 = fireScroll (say ["@read7"] (withHero hero g))
  | isWeapon kind = sound 500 8 1 (say ["@wield", " ", itemName lore kind] (withHero (Hero x y hp mhp mi kind a f gold (back w) c k sc) g))
  | isArmour kind = sound 400 8 1 (say ["@wear", " ", itemName lore kind] (withHero (Hero x y hp mhp mi w kind f gold (back a) c k sc) g))
  | kind == 14 = sound 300 10 0 (say ["@eat"] (withHero (Hero x y hp mhp mi w a (min 1200 (f + 600)) gold rest' c k sc) g))
  | otherwise = g
  where
    kind = inv !! i
    rest' = take i inv ++ drop (i + 1) inv
    hero = Hero x y hp mhp mi w a f gold rest' c k sc
    back old = if old >= 0 then rest' ++ [old] else rest'
    Level m _ v = lv

withLevel :: Level -> Game -> Game
withLevel lv (Game ph d _ h ms is seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs

know :: Int -> Game -> Game
know kind (Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs) =
  Game ph d lv h ms is seed msgs menu t fx (take (kind + 5) lore ++ [1] ++ drop (kind + 6) lore) best turns sfxs

drink :: Int -> Game -> Game
drink kind g = sound 600 12 0 (say ["@drink" ++ show kind] (withHero hero g))
  where
    Hero x y hp mhp mi w a f gold inv c k sc = heroOf g
    hero = case kind of
      0 -> Hero x y (min mhp (hp + 12)) mhp mi w a f gold inv c k sc
      1 -> Hero x y hp mhp (mi + 1) w a f gold inv c k sc
      2 -> Hero x y (hp + 6) (mhp + 6) mi w a f gold inv c k sc
      3 -> Hero x y (max 1 (hp - 5)) mhp mi w a f gold inv c k sc
      _ -> Hero x y hp mhp mi w a f gold inv 8 k sc

teleport :: Game -> Game
teleport g = sound 1200 20 0 (withHero (Hero x y hp mhp mi w a f gold inv c k sc) g2)
  where
    (x, y, g2) = randomFloor 40 g
    Hero _ _ hp mhp mi w a f gold inv c k sc = heroOf g

-- a free room floor somewhere on this level (or where you stand, if none turns up)
randomFloor :: Int -> Game -> (Int, Int, Game)
randomFloor 0 g = (hx, hy, g) where Hero hx hy _ _ _ _ _ _ _ _ _ _ _ = heroOf g
randomFloor n g = if tileAt lv x y == '.' && null (monAt ms x y) && (x /= hx || y /= hy) then (x, y, g3) else randomFloor (n - 1) g3
  where
    (x, g2) = roll mapW g
    (y, g3) = roll mapH g2
    Game _ _ lv (Hero hx hy _ _ _ _ _ _ _ _ _ _ _) ms _ _ _ _ _ _ _ _ _ _ = g

-- every monster you can see takes 6 damage
fireScroll :: Game -> Game
fireScroll g@(Game _ _ lv _ ms _ _ _ _ _ _ _ _ _ _) =
  sound 100 30 4 (foldl burn g (filter (\(Mon _ a b _ _ _) -> visible lv a b) ms))
  where
    burn g2 m@(Mon kind a b hp mood n)
      | hp <= 6 = kill m 6 g2
      | otherwise = addFx (Fx a b 35 20) (withMons (replaceMon (Mon kind a b (hp - 6) (max 1 mood) n) (monsOf g2)) g2)

monsOf :: Game -> [Mon]
monsOf (Game _ _ _ _ ms _ _ _ _ _ _ _ _ _ _) = ms

-- ---------------- drawing ----------------
appDraw :: Game -> [Shape]
appDraw g@(Game ph d lv h ms is seed msgs menu t fx lore best turns sfxs)
  | ph == 0 = title g
  | otherwise = [Fill 0] ++ world g ++ hud g ++ overlay ++ tones
  where
    tones = map (\(f, l, wv) -> Tone f l wv) sfxs
    overlay
      | ph == 2 = packScreen g
      | ph == 5 = logScreen g
      | ph == 3 = banner "dead" 8 g
      | ph == 4 = banner "won" 10 g
      | otherwise = []

camera :: Hero -> (Int, Int)
camera (Hero x y _ _ _ _ _ _ _ _ _ _ _) = (clamp 0 (mapW - viewW) (x - viewW `div` 2), clamp 0 (mapH - viewH) (y - viewH `div` 2))

world :: Game -> [Shape]
world (Game _ _ lv@(Level m seen v) h@(Hero hx hy _ _ _ _ _ _ _ _ _ _ _) ms is _ _ _ t fx lore _ _ _) =
  tiles ++ itemShapes ++ monShapes ++ [Sprite 8 (px hx) (py hy)] ++ concatMap fxShape fx
  where
    (cx, cy) = camera h
    shaking = any (\(Fx _ _ s _) -> s == 99) fx -- you were hurt: the view shakes a little
    ox = if shaking then [-2, 2, -1, 1] !! (t `mod` 4) else 0
    px x = (x - cx) * 16 + ox
    py y = (y - cy) * 16
    tiles = [ Sprite (tileSprite (m ! i) (v ! i)) (sx * 16 + ox) (sy * 16)
            | sy <- [0 .. viewH - 1], sx <- [0 .. viewW - 1], let i = idx (cx + sx) (cy + sy), seen ! i ]
    itemShapes = [ Sprite (itemSprite lore k) (px x) (py y) | Item k x y <- is, v ! idx x y, onView x y ]
    monShapes = concat [ [Sprite (9 + k) (px x) (py y)]
                         ++ (if hp < monHp k then [Box (px x + 2) (py y) (hp * 12 `div` monHp k) 2 8] else [])
                       | Mon k x y hp _ _ <- ms, v ! idx x y, onView x y ]
    onView x y = x >= cx && y >= cy && x < cx + viewW && y < cy + viewH
    fxShape (Fx x y s f)
      | s == 99 || not (onView x y) = []
      | s < 0 = [Text (show (negate s)) (px x + 5) (py y - 4 - (30 - f) `div` 3) 10]
      | s == 32 = [Gore 32 (px x) (py y)]
      | s == 36 = if v ! idx x y then [Sprite 36 (px x) (py y)] else []
      | otherwise = [Sprite s (px x) (py y)]

tileSprite :: Char -> Bool -> Int
tileSprite c lit = base + (if lit then 0 else 4)
  where base = if c == '#' then 1 else if c == ',' then 2 else if c == '>' then 3 else 0

hud :: Game -> [Shape]
hud (Game _ d _ (Hero _ _ hp mhp mi w a f gold _ _ _ sc) _ _ _ msgs _ _ _ _ _ _ _) =
  [ Box 0 160 320 20 17, Line 0 160 319 160 5
  , Label "hp" "" 4 163 7, Box 26 164 60 5 2, Box 26 164 (max 0 hp * 60 `div` max 1 mhp) 5 (if hp * 3 < mhp then 8 else 11)
  , Text (show hp ++ "/" ++ show mhp) 4 172 7
  , Label "depth" (" " ++ show d) 96 163 13, Label "gold" (" " ++ show gold) 96 172 10
  , Label (if f <= 0 then "starving" else if f < 150 then "hungry" else "fed") "" 160 163 (if f < 150 then 8 else 11)
  , Label "atk" (" " ++ show (2 + mi + weaponBonus w)) 160 172 6, Label "def" (" " ++ show (armourBonus a)) 226 172 6
  , Label "score" (" " ++ show sc) 226 163 7 ]
  ++ messages
  where
    messages = case msgs of
      (m1:m2:_) -> [Box 0 0 320 19 0, Phrase m2 3 1 13, Phrase m1 3 10 7]
      [m1] -> [Box 0 0 320 10 0, Phrase m1 3 1 7]
      [] -> []

packScreen :: Game -> [Shape]
packScreen (Game _ _ _ (Hero _ _ _ _ _ w a _ _ inv _ _ _) _ _ _ _ menu _ _ lore _ _ _) =
  [Box 20 18 280 142 1, Frame 20 18 280 142 13, Label "pack" "" 30 24 10]
  ++ concat (zipWith row [0 ..] inv)
  ++ [Label "pack_keys" "" 30 148 13]
  ++ [Phrase ["@wielding", " ", if w >= 0 then itemName lore w else "-"] 160 24 6]
  where
    row i k = [ Box 26 (36 + i * 9) 268 9 (if i == menu then 5 else 1)
              , Phrase [itemName lore k] 40 (37 + i * 9) (if i == menu then 10 else 7) ]

logScreen :: Game -> [Shape]
logScreen (Game _ _ _ _ _ _ _ msgs _ _ _ _ _ _ _) =
  [Box 6 6 308 150 0, Frame 6 6 308 150 13, Label "log" "" 14 10 10]
  ++ zipWith (\i m -> Phrase m 14 (24 + i * 9) (if i == 0 then 7 else 6)) [0 ..] (reverse (take 14 msgs))
  ++ [Label "log_keys" "" 14 146 13]

banner :: String -> Int -> Game -> [Shape]
banner key col (Game _ d _ (Hero _ _ _ _ _ _ _ _ gold _ _ k sc) _ _ _ _ _ t _ _ _ _ _) =
  [ Box 30 40 260 84 0, Frame 30 40 260 84 col, Label key "" 40 48 col
  , Label "score" (" " ++ show sc) 40 66 7, Label "depth" (" " ++ show d) 40 76 7, Label "kills" (" " ++ show k) 40 86 7 ]
  ++ (if t > 60 then [Label "press" "" 40 106 13] else [])

title :: Game -> [Shape]
title (Game _ _ _ _ _ _ _ _ _ t _ _ best _ _) =
  [ Fill 0 ] ++ torches ++
  [ Sprite 8 152 34, Label "title" "" 124 60 9, Label "tagline" "" 20 80 7
  , Label "keys1" "" 20 104 13, Label "keys2" "" 20 114 13
  , if best >= 60000 then Label "best_won" "" 20 140 10 else Label "best" (" " ++ show (best `div` 10000)) 20 140 6
  , Label "best_score" (" " ++ show (best `mod` 10000)) 160 140 6 ]
  ++ (if (t `div` 30) `mod` 2 == 0 then [Label "press" "" 124 160 10] else [])
  where torches = [Sprite 1 (x * 16) 0 | x <- [0 .. 19]] ++ [Sprite (37 + (t `div` 8) `mod` 2) (x * 16) 16 | x <- [2, 17]]
