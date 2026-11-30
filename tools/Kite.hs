-- The KITE-16 game types for GHC, so tools/fidelity.py can compile every KITE Haskell program
-- with a real Haskell compiler. Keep in sync with the game part of data/core/kite/Prelude.hs.
module Kite where

data Shape = Circle Int Int Int Int | Box Int Int Int Int Int | Text String Int Int Int | Line Int Int Int Int Int
data Effect = Say String | SetSpeed Double | SetHearts Int | Background Int | AddScore Int | Spawn String Int Int
data Move = Chase Double | Wander Double | Stay
data Input = Input Bool Bool Bool Bool Bool Bool Double Double
