-- City Coin Quest (Haskell) - collect every coin!
import Kite

start :: Int -> [Effect]
start _ = [Say "Find all the coins!"]

enemy :: Double -> Move
enemy _ = Wander 0.3

collect :: String -> [Effect]
collect "Gem" = [AddScore 5, Say "A gem!"]
collect _ = []
