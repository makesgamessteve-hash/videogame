-- Dungeon Bug Hunt (Haskell) - fix every monster!
import Kite

enemy :: Double -> Move
enemy d
  | d < 5 = Chase 1.0
  | otherwise = Wander 0.3

defeat :: String -> [Effect]
defeat name = [AddScore 10, Say (name ++ " is fixed!")]
