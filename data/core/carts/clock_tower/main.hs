-- Clock Tower - a KITE Haskell game.
-- Every part is a pure function: the KITE asks a question,
-- the code answers, and nothing is ever changed in place.
import Kite

-- the world: how many frames have passed, and the chimes you rang
data World = World Int Int

initial :: World
initial = World 0 0

-- press A while the hand passes twelve to ring a chime
step :: Input -> World -> World
step (Input _ _ _ _ a _ _ _) (World t c)
  | a && onTime t = World (t + 1) (c + 1)
  | otherwise = World (t + 1) c

onTime :: Int -> Bool
onTime t = t `mod` 240 < 20

view :: World -> [Shape]
view (World t c) =
  [ Circle 214 26 16 1
  , Line 214 26 (214 + dx) (26 - dy) 10
  , Text ("Chimes: " ++ show c) 150 50 7
  ]
  where
    angle = fromIntegral (t `mod` 240) * 2 * pi / 240
    dx = round (13 * sin angle)
    dy = round (13 * cos angle)

start :: Int -> [Effect]
start n = [Say ("The tower, floor " ++ show (n + 1)), SetSpeed 1.2, Background 1]

enemy :: Double -> Move
enemy d
  | d < 4 = Chase 0.8
  | otherwise = Wander 0.4

collect :: String -> [Effect]
collect "Gem" = [AddScore 2, Say "Tick tock!"]
collect _ = []
