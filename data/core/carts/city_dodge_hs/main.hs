-- City Dash & Dodge (Haskell) - you are fast, they are faster!
import Kite

start :: Int -> [Effect]
start _ = [SetSpeed 1.6, SetHearts 5, Say "Dodge them all!"]

enemy :: Double -> Move
enemy _ = Chase 0.9
