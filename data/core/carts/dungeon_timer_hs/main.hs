-- Dungeon Time Trial (Haskell) - how fast can you reach the exit?
import Kite

data World = World Int

initial :: World
initial = World 0

step :: Input -> World -> World
step _ (World t) = World (t + 1)

view :: World -> [Shape]
view (World t) = [Text ("Time " ++ show (t `div` 60)) 160 2 7]
